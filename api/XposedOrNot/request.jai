// The client, and the exchange every endpoint goes through: spacing, headers, retries, errors.

XposedOrNot :: struct {
    api_key: string; // "": the free API
    base_url := "https://api.xposedornot.com";
    plus_base_url := "https://plus-api.xposedornot.com";
    passwords_base_url := "https://passwords.xposedornot.com";

    timeout := 30_000; // ms for each attempt, 1000 to 300000
    retries := 3; // 0 to 10, so at most retries + 1 attempts
    headers: [] Http.Header_Field; // sent with every request

    min_request_interval := 1000; // ms between requests; ignored with an api_key
    backoff := 1000; // ms before the first retry, doubling up to 10 s

    // Replaces the network, for tests or a transport of your own. null: Extensions/Http.
    transport: Xon_Transport;
    transport_data: *void;

    next_request_ms: s64; // internal: when the free API may next be called
}

Xon_Request :: struct {
    method: Http.Method;
    url: string;
    headers: [] Http.Header_Field;
    timeout: int;
}

Xon_Reply :: struct {
    status: int;
    body: string; // in temporary storage
}

// Returns a reply for any HTTP status; an error (.TIMEOUT or .NETWORK) only when there is none.
Xon_Transport :: #type (data: *void, request: Xon_Request) -> Xon_Reply, Xon_Error;

// The default transport. Public so that your own can wrap it, to log or count requests.
http_transport :: (data: *void, request: Xon_Request) -> Xon_Reply, Xon_Error {
    client: Http.Client;
    client.timeout = request.timeout;
    client.user_agent = "xposedornot-jai/0.1.0";

    response, error := Http.send(*client, .{ method = request.method, url = request.url, headers = request.headers });
    defer Http.close(*response);

    if error.kind != .NONE return .{}, transport_error(error);

    text, read_error := Http.read_text(*response);
    if read_error.kind != .NONE return .{}, transport_error(read_error);
    defer free(text);

    return .{ response.status, copy_string(text,, temp) }, .{};
}

#scope_module

MAX_BACKOFF_MS :: 10_000;

send_request :: (xon: *XposedOrNot, method: Http.Method, url: string) -> body: string, Xon_Error {
    problem := validate(xon);
    if problem.kind != .NONE return "", problem;

    transport := xon.transport;
    if !transport transport = http_transport;

    request := Xon_Request.{ method, url, request_headers(xon), xon.timeout };
    attempts := xon.retries + 1;
    last: Xon_Error;

    for attempt: 1..attempts {
        if !wait_for_rate_limit(xon) return "", failure(.TIMEOUT, "Timed out waiting for the rate limit");

        reply, error := transport(xon.transport_data, request);

        if error.kind == .NONE {
            if !xon.api_key.count xon.next_request_ms = max(xon.next_request_ms, now_ms() + xon.min_request_interval);
            if reply.status >= 200 && reply.status < 300 return reply.body, .{};

            error = status_error(reply);
        }

        last = error;

        // Other 4xx answers and timeouts are final.
        retry := error.kind == .NETWORK || error.kind == .RATE_LIMITED || error.kind == .SERVER
            || (error.kind == .API && error.status < 400);

        if !retry || attempt == attempts break;

        delay := ifx error.retry_after > 0 then error.retry_after * 1000
            else min(xon.backoff << (attempt - 1), MAX_BACKOFF_MS);

        if !pause(delay) return "", failure(.TIMEOUT, "Timed out waiting to retry");
    }

    if last.kind == .NETWORK && attempts > 1 {
        last.message = tprint("Request failed after % attempts: %", attempts, last.message);
    }

    return "", last;
}

// `base` + `path`, whether or not `base` ends in a slash. In temporary storage.
join_url :: (base: string, path: string) -> string {
    trimmed := base;
    while trimmed.count && trimmed[trimmed.count - 1] == #char "/" trimmed.count -= 1;

    return tprint("%1%2", trimmed, path);
}

// null means "nothing" in this API, and Json rejects it for a plain field, so drop those
// members before decoding; the fields then keep their defaults.
decode :: (body: string, $T: Type) -> T, Xon_Error {
    tree, parse_problem := from_json(Json_Value, body,, temp);
    if parse_problem.kind != .NONE return .{}, decode_failure(parse_problem);

    strip_nulls(*tree);

    value, problem := from_json(T, *tree, .{ missing_fields_default = true });
    if problem.kind != .NONE return .{}, decode_failure(problem);

    return value, .{};
}

#scope_file

decode_failure :: (problem: Json_Error) -> Xon_Error {
    return failure(.DECODE, tprint("Unexpected response: % (%)", problem.message, json_path_text(problem)));
}

strip_nulls :: (value: *Json_Value) {
    kept := 0;

    for value.members {
        if it.value.kind == .NULL continue;

        value.members[kept] = it;
        strip_nulls(*value.members[kept].value);
        kept += 1;
    }

    value.members.count = kept;

    for *value.items strip_nulls(it);
}

request_headers :: (xon: *XposedOrNot) -> [] Http.Header_Field {
    list: [..] Http.Header_Field;
    list.allocator = temp;

    // A later header replaces an earlier one of the same name.
    put :: (list: *[..] Http.Header_Field, name: string, value: string) {
        for *list.* {
            if equal_nocase(it.name, name) {
                it.value = value;
                return;
            }
        }

        array_add(list, .{ name, value, Http.lookup_header_name(name) });
    }

    put(*list, "Content-Type", "application/json");
    put(*list, "Accept", "application/json");
    for xon.headers put(*list, it.name, it.value);
    if xon.api_key.count put(*list, "x-api-key", xon.api_key);

    return list;
}

now_ms :: () -> s64 {
    milliseconds := to_milliseconds(current_time_monotonic());

    return milliseconds;
}

// False when the caller's deadline or cancel ended the wait.
pause :: (milliseconds: s64) -> bool {
    if milliseconds <= 0 return true;
    if Io.in_scheduler() return Io.sleep(milliseconds) == .NONE;

    sleep_milliseconds(xx milliseconds);

    return true;
}

// The slot is reserved before sleeping, so fibers sharing a client queue up.
wait_for_rate_limit :: (xon: *XposedOrNot) -> bool {
    if xon.api_key.count return true;

    now := now_ms();
    slot := max(now, xon.next_request_ms);
    xon.next_request_ms = slot + xon.min_request_interval;

    return pause(slot - now);
}

Error_Body :: struct {
    Error: string;
    error: string;
    message: string;
    detail: string;
    retry_after: int;
    retryAfter: int;
}

status_error :: (reply: Xon_Reply) -> Xon_Error {
    status := reply.status;
    kind: Xon_Error_Kind = .API;

    if status == 401 kind = .AUTHENTICATION;
    else if status == 404 kind = .NOT_FOUND;
    else if status == 429 kind = .RATE_LIMITED;
    else if status >= 500 kind = .SERVER;

    // Not JSON (a proxy's error page, say): the text itself is the message.
    body, problem := decode(reply.body, Error_Body);
    message := reply.body;

    if problem.kind == .NONE {
        message = "";

        for string.[body.Error, body.error, body.message, body.detail] {
            if it.count {
                message = it;
                break;
            }
        }
    }

    if message.count > 300 message.count = 300;
    if !message.count message = tprint("API error: %", status);

    error := failure(kind, message, status);

    if problem.kind == .NONE {
        if kind == .RATE_LIMITED error.retry_after = ifx body.retry_after then body.retry_after else body.retryAfter;
        free_json(*body);
    }

    return error;
}

transport_error :: (error: Http.Client_Error) -> Xon_Error {
    kind: Xon_Error_Kind = ifx error.kind == .TIMED_OUT then Xon_Error_Kind.TIMEOUT else .NETWORK;

    return failure(kind, Http.error_text(error));
}
