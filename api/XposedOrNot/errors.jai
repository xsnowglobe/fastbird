Xon_Error_Kind :: enum u8 {
    NONE;
    VALIDATION; // bad input or configuration; nothing was sent
    AUTHENTICATION; // 401, or a call that needs an api_key without one
    NOT_FOUND; // 404; the endpoints turn this into a "not found" result where that is expected
    RATE_LIMITED; // 429
    SERVER; // 5xx
    API; // any other status outside 2xx
    TIMEOUT; // an attempt (or a wait inside your own deadline) ran out of time; not retried
    NETWORK; // no usable answer: DNS, TCP, TLS, ...
    DECODE; // a 2xx answer that is not the expected JSON
}

Xon_Error :: struct {
    kind: Xon_Error_Kind;
    message: string;
    status: int; // the HTTP status, 0 when there was none
    retry_after: int; // seconds, for RATE_LIMITED; 0 when the server did not say
    field: string; // for VALIDATION: which input was wrong
}

error_text :: (error: Xon_Error) -> string {
    if error.kind == .NONE return "no error";
    if error.status return tprint("% (HTTP %): %", error.kind, error.status, error.message);

    return tprint("%: %", error.kind, error.message);
}

#scope_module

failure :: (kind: Xon_Error_Kind, message: string, status := 0) -> Xon_Error {
    return .{ kind = kind, message = copy_string(message,, temp), status = status };
}

invalid :: (field: string, message: string) -> Xon_Error {
    return .{ kind = .VALIDATION, field = field, message = copy_string(message,, temp) };
}
