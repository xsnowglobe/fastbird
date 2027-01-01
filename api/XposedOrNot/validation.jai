// Trimmed and lowercased, as it is sent. The result is in temporary storage.
normalize_email :: (email: string) -> string {
    return to_lower_copy(trim(email),, temp);
}

// The rules of the JS SDK: ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)*\.[a-zA-Z]{2,}$
// with no "..", at most 254 bytes, surrounding spaces ignored.
validate_email :: (email: string) -> Xon_Error {
    text := trim(email);
    if !text.count return invalid("email", "Email is required");

    bad := invalid("email", "Invalid email format");
    if find_index_from_left(text, "..") >= 0 return bad;

    at := find_index_from_left(text, #char "@");
    if at < 1 return bad;

    for 0..at - 1 {
        c := text[it];
        if !is_letter(c) && !is_digit_byte(c) && c != #char "." && c != #char "_" && c != #char "%" && c != #char "+" && c != #char "-" return bad;
    }

    // Dot-separated labels; there must be at least two, and the last one all letters.
    labels := 0;
    length := 0;
    letters_only := true;

    for at + 1..text.count - 1 {
        c := text[it];

        if c == #char "." {
            if !length return bad;
            labels += 1;
            length = 0;
            letters_only = true;
            continue;
        }

        if !is_letter(c) && !is_digit_byte(c) && c != #char "-" return bad;
        if !is_letter(c) letters_only = false;
        length += 1;
    }

    if labels < 1 || length < 2 || !letters_only return bad;
    if text.count > 254 return invalid("email", "Email is too long (max 254 characters)");

    return .{};
}

// Checks a client's settings. Every call does this first; call it yourself to fail early.
validate :: (xon: *XposedOrNot) -> Xon_Error {
    if xon.api_key.count && !trim(xon.api_key).count return invalid("api_key", "Invalid api_key: must not be blank");

    // All three, since the api_key is sent to each.
    if !is_https(xon.base_url) return invalid("base_url", "Invalid base_url: must be an https:// URL");
    if !is_https(xon.plus_base_url) return invalid("plus_base_url", "Invalid plus_base_url: must be an https:// URL");
    if !is_https(xon.passwords_base_url) return invalid("passwords_base_url", "Invalid passwords_base_url: must be an https:// URL");

    if xon.timeout < 1000 || xon.timeout > 300_000 return invalid("timeout", "Invalid timeout: must be between 1000 and 300000 ms");
    if xon.retries < 0 || xon.retries > 10 return invalid("retries", "Invalid retries: must be between 0 and 10");

    return .{};
}

#scope_file

is_letter :: (c: u8) -> bool {
    return (c >= #char "a" && c <= #char "z") || (c >= #char "A" && c <= #char "Z");
}

is_digit_byte :: (c: u8) -> bool {
    return c >= #char "0" && c <= #char "9";
}

is_https :: (text: string) -> bool {
    url, problem := Http.parse_url(text);

    return problem == .NONE && url.secure;
}
