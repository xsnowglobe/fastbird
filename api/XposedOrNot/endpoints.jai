// The five calls of the SDK.

// Which breaches an address is in. With an api_key this goes to the Plus API, which also fills
// `details`; `include_details` only affects the free API.
check_email :: (xon: *XposedOrNot, email: string, include_details := false) -> Email_Check, Xon_Error {
    problem := validate_email(email);
    if problem.kind != .NONE return .{}, problem;

    segment := Http.percent_encode(normalize_email(email),, temp);
    plus := xon.api_key.count > 0;

    url: string;
    if plus {
        url = join_url(xon.plus_base_url, tprint("/v3/check-email/%?detailed=true", segment));
    } else {
        url = join_url(xon.base_url, tprint("/v1/check-email/%", segment));
        if include_details url = tprint("%?include_details=true", url);
    }

    result: Email_Check;

    body, error := send_request(xon, .GET, url);

    if error.kind == .NOT_FOUND {
        result.email = copy_string(email);
        return result, .{};
    }

    if error.kind != .NONE return .{}, error;

    answered_for: string;

    if plus {
        response, decode_error := decode(body, Plus_Response);
        if decode_error.kind != .NONE return .{}, decode_error;

        answered_for = copy_string(response.email,, temp);
        free(response.email);
        result.details = response.breaches; // now the result's to free

        for result.details array_add(*result.breaches, copy_string(it.breach_id));
    } else {
        response, decode_error := decode(body, Free_Response);
        if decode_error.kind != .NONE return .{}, decode_error;
        defer free_json(*response);

        answered_for = copy_string(response.email,, temp);

        // The names arrive as a list of lists.
        for group: response.breaches {
            for group array_add(*result.breaches, copy_string(it));
        }
    }

    result.email = copy_string(ifx answered_for.count then answered_for else email);
    result.found = result.breaches.count > 0;

    return result, .{};
}

// Every known breach, or those of one domain or breach ID.
get_breaches :: (xon: *XposedOrNot, domain := "", breach_id := "") -> [] Breach, Xon_Error {
    url := join_url(xon.base_url, "/v1/breaches");
    separator := "?";

    if domain.count {
        url = tprint("%1%2domain=%3", url, separator, Http.percent_encode(domain,, temp));
        separator = "&";
    }

    if breach_id.count url = tprint("%1%2breach_id=%3", url, separator, Http.percent_encode(breach_id,, temp));

    body, error := send_request(xon, .GET, url);
    if error.kind != .NONE return .[], error;

    response, decode_error := decode(body, Breaches_Response);
    if decode_error.kind != .NONE return .[], decode_error;

    return response.exposedBreaches, .{};
}

// Breaches, pastes and risk metrics for an address. `token` unlocks sensitive breaches.
get_breach_analytics :: (xon: *XposedOrNot, email: string, token := "") -> Breach_Analytics, Xon_Error {
    problem := validate_email(email);
    if problem.kind != .NONE return .{}, problem;

    url := join_url(xon.base_url, tprint("/v1/breach-analytics?email=%", Http.percent_encode(normalize_email(email),, temp)));
    if token.count url = tprint("%1&token=%2", url, Http.percent_encode(token,, temp));

    result: Breach_Analytics;

    body, error := send_request(xon, .GET, url);

    if error.kind == .NOT_FOUND {
        result.email = copy_string(email);
        return result, .{};
    }

    if error.kind != .NONE return .{}, error;

    analytics, decode_error := decode(body, Analytics);
    if decode_error.kind != .NONE return .{}, decode_error;

    result.analytics = analytics;
    result.email = copy_string(email);
    result.raw = copy_string(body);

    pastes := analytics.exposed_pastes;
    result.found = analytics.exposed_breaches.breaches_details.count > 0
        || (pastes.kind == .ARRAY && pastes.items.count > 0);

    return result, .{};
}

// How often a password appears in breaches. The password never leaves the machine: only the
// first 10 hex digits of its Keccak-512 hash are sent.
check_password :: (xon: *XposedOrNot, password: string) -> Password_Check, Xon_Error {
    if !password.count return .{}, invalid("password", "Password is required");

    prefix := keccak512_hex(password);
    prefix.count = 10;

    result: Password_Check;

    body, error := send_request(xon, .GET, join_url(xon.passwords_base_url, tprint("/api/v1/pass/anon/%", prefix)));

    if error.kind == .NOT_FOUND {
        result.anon = copy_string(prefix);
        return result, .{};
    }

    if error.kind != .NONE return .{}, error;

    response, decode_error := decode(body, Password_Response);
    if decode_error.kind != .NONE return .{}, decode_error;
    defer free_json(*response);

    data := *response.SearchPassAnon;
    result.anon = copy_string(ifx data.anon.count then data.anon else prefix);

    // `count` arrives as a string, but a number is accepted too.
    if data.count.kind == .STRING || data.count.kind == .NUMBER {
        result.count = string_to_int(data.count.text,, temp);
    }

    result.found = result.count > 0;
    result.has_characteristics, result.characteristics = parse_characteristics(data.characteristics);

    return result, .{};
}

// Exposed addresses on the domains verified for your api_key.
get_domain_breaches :: (xon: *XposedOrNot) -> Domain_Breaches, Xon_Error {
    if !xon.api_key.count {
        return .{}, failure(.AUTHENTICATION, "An API key is required for domain breach monitoring. Get one at console.xposedornot.com");
    }

    body, error := send_request(xon, .POST, join_url(xon.base_url, "/v1/domain-breaches/"));
    if error.kind != .NONE return .{}, error;

    result, decode_error := decode(body, Domain_Breaches);

    return result, decode_error;
}

#scope_file

Free_Response :: struct {
    email: string;
    breaches: [][] string;
}

Plus_Response :: struct {
    email: string;
    breaches: [] Breach_Info;
}

Breaches_Response :: struct {
    exposedBreaches: [] Breach;
}

Password_Data :: struct {
    anon: string;
    characteristics: string; @json(rename=char)
    count: Json_Value;
}

Password_Response :: struct {
    SearchPassAnon: Password_Data;
}

// "D:3;A:8;S:0;L:11". False when no part is recognised.
parse_characteristics :: (text: string) -> bool, Password_Characteristics {
    parsed: Password_Characteristics;
    any := false;

    for split(text, #char ";",, temp) {
        if it.count < 2 || it[1] != #char ":" continue;

        number := it;
        advance(*number, 2);
        value := string_to_int(number);

        if it[0] == {
            case #char "D"; parsed.digits = value;
            case #char "A"; parsed.alphabets = value;
            case #char "S"; parsed.special = value;
            case #char "L"; parsed.length = value;
            case; continue;
        }

        any = true;
    }

    return any, parsed;
}
