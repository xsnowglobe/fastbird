# XposedOrNot for Jai (Jacket)

A port of the npm package [`xposedornot`](https://github.com/XposedOrNot/XposedOrNot-JS) 0.2.0.
Tested with Jacket 0.48.1.

## Install

Copy this folder to `modules/XposedOrNot` in your project (or `jacket dep add` it once it is in
a git repository), then:

```jai
#import "Basic";
#import "XposedOrNot";

main :: () {
    xon: XposedOrNot;

    result, error := check_email(*xon, "test@example.com");
    if error.kind != .NONE { print("%\n", error_text(error)); return; }
    defer free_result(*result);

    print("% %\n", result.found, result.breaches);
}
```

## API

| npm | Jai |
| --- | --- |
| `new XposedOrNot(config)` | `xon: XposedOrNot;` then set fields |
| `xon.checkEmail(email, { includeDetails })` | `check_email(*xon, email, include_details)` |
| `xon.getBreaches({ domain, breachId })` | `get_breaches(*xon, domain, breach_id)` |
| `xon.getBreachAnalytics(email, { token })` | `get_breach_analytics(*xon, email, token)` |
| `xon.checkPassword(password)` | `check_password(*xon, password)` |
| `xon.getDomainBreaches()` | `get_domain_breaches(*xon)` |
| thrown error classes | `Xon_Error.kind` |

Config fields: `api_key`, `base_url`, `timeout` (ms), `retries`, `headers`, plus
`plus_base_url`, `passwords_base_url`, `min_request_interval`, `backoff` and `transport`.

## Differences from the npm package

- Settings are checked on each call, or by `validate(*xon)`, not in a constructor.
- An empty `api_key` means the free API.
- `get_domain_breaches` posts to `/v1/domain-breaches/`, with the slash, as the API docs write it.
- A `detail` field is used as the error message, which is how the API reports a bad key.
- `Breach` also has `added_date`, and `Breach_Analytics` keeps the `raw` body.

## Worth knowing

- `include_details` sends `include_details=true`, as the npm package does. The API docs name that
  parameter `details`, and either way the result only carries breach names.
- The parsers are tested against samples from the API docs, not against the live service.
- MIT licensed, like the package this is ported from (see `LICENSE`).

## Test

    jacket test

The tests use a fake transport and need no network.
