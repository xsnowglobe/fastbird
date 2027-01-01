#import "Basic";
#import "Extensions/Testing";
Io :: #import "Extensions/Io";
#import "Extensions/Json";
#import,dir "..";

// Replies are played in order (the last one repeats); requests are recorded.
Fake :: struct {
    replies: [] Xon_Reply;
    failures: [] Xon_Error_Kind; // same indexing; .NONE or missing: deliver the reply
    calls: int;
    url: string;
    method: string;
    api_key: string;
}

fake_transport :: (data: *void, request: Xon_Request) -> Xon_Reply, Xon_Error {
    fake := cast(*Fake) data;
    index := fake.calls;
    fake.calls += 1;

    fake.url = tprint("%", request.url);
    fake.method = tprint("%", request.method);
    fake.api_key = "";
    for request.headers if it.name == "x-api-key" fake.api_key = it.value;

    if index < fake.failures.count && fake.failures[index] != .NONE {
        return .{}, .{ kind = fake.failures[index], message = "boom" };
    }

    return fake.replies[min(index, fake.replies.count - 1)], .{};
}

client_for :: (fake: *Fake, api_key := "") -> XposedOrNot {
    xon: XposedOrNot;
    xon.api_key = api_key;
    xon.min_request_interval = 0;
    xon.backoff = 0;
    xon.transport = fake_transport;
    xon.transport_data = fake;
    return xon;
}

keccak_vectors :: () {
    expect_equal(keccak512_hex(""), "0eab42de4c3ceb9235fc91acffe746b29c29a8c366b7c60e4e67c466f36a4304c00fa9caf9d87976ba469bcbe06713b435f091ef2769fb160cdab33d3670680e");
    expect_equal(keccak512_hex("test"), "1e2e9fc2002b002d75198b7503210c05a1baac4560916a3c6d93bcce3a50d7f00fd395bf1647b9abb8d1afcc9c76c289b0c9383ba386a956da4b38934417789e");
    expect_equal(keccak512_hex("pass"), "adf34f3e63a8e0bd2938f3e09ddc161125a031c3c86d06ec59574a5c723e7fdbe04c2c15d9171e05e90a9c822936185f12b9d7384b2bedb02e75c4c5fe89e4d4");
} @test

emails :: () {
    for string.["a@b.co", "  User+tag@Mail.Example.COM ", "x_%-@a-b.io"] expect_equal(validate_email(it).kind, .NONE, it);
    for string.["", "a", "@b.co", "a@b", "a@b.c", "a@b.c0", "a@@b.co", "a..b@c.co", "a@.co", "a@b..co", "a b@c.co"] {
        expect_equal(validate_email(it).kind, .VALIDATION, it);
    }
} @test

free_email_found :: () {
    fake := Fake.{ replies = .[.{ 200, "{\"breaches\":[[\"Tesco\",\"SweClockers\"]],\"email\":\"test@example.com\",\"status\":\"success\"}" }] };
    xon := client_for(*fake);

    result, error := check_email(*xon, " Test@Example.com ", include_details = true);
    defer free_result(*result);

    require_equal(error.kind, .NONE);
    expect(result.found);
    expect_equal(result.breaches.count, 2);
    expect_equal(result.breaches[1], "SweClockers");
    expect_equal(fake.url, "https://api.xposedornot.com/v1/check-email/test%40example.com?include_details=true");
    expect_equal(fake.api_key, "");
} @test

free_email_not_found :: () {
    replies := Xon_Reply.[.{ 404, "{\"Error\":\"Not found\",\"email\":null}" }, .{ 200, "{\"Error\":\"Not found\",\"email\":null}" }];

    for replies {
        fake := Fake.{ replies = .[it] };
        xon := client_for(*fake);

        result, error := check_email(*xon, "nobody@example.com");
        defer free_result(*result);

        expect_equal(error.kind, .NONE);
        expect(!result.found);
        expect_equal(result.email, "nobody@example.com");
        expect_equal(fake.calls, 1);
    }
} @test

plus_email :: () {
    fake := Fake.{ replies = .[.{ 200, "{\"status\":\"success\",\"email\":\"a@b.co\",\"breaches\":[{\"breach_id\":\"Adobe\",\"xposed_records\":5,\"seniority\":null}]}" }] };
    xon := client_for(*fake, "secret");

    result, error := check_email(*xon, "a@b.co");
    defer free_result(*result);

    require_equal(error.kind, .NONE);
    require_equal(result.details.count, 1);
    expect_equal(result.details[0].xposed_records, 5);
    expect_equal(result.breaches[0], "Adobe");
    expect_equal(fake.url, "https://plus-api.xposedornot.com/v3/check-email/a%40b.co?detailed=true");
    expect_equal(fake.api_key, "secret");
} @test

breaches :: () {
    fake := Fake.{ replies = .[.{ 200, "{\"status\":\"success\",\"exposedBreaches\":[{\"breachID\":\"Habibs\",\"breachedDate\":\"2021-08-01T00:00:00+00:00\",\"domain\":\"habibs.com.br\",\"exposedData\":[\"Names\",\"IP addresses\"],\"exposedRecords\":3519666,\"referenceURL\":null,\"searchable\":true,\"sensitive\":false,\"verified\":true}]}" }] };
    xon := client_for(*fake);

    list, error := get_breaches(*xon, domain = "habibs.com.br", breach_id = "Ha bibs");
    defer free_result(*list);

    require_equal(error.kind, .NONE);
    require_equal(list.count, 1);
    expect_equal(list[0].breach_id, "Habibs");
    expect_equal(list[0].exposed_data[1], "IP addresses");
    expect_equal(list[0].exposed_records, 3519666);
    expect(list[0].verified);
    expect_equal(fake.url, "https://api.xposedornot.com/v1/breaches?domain=habibs.com.br&breach_id=Ha%20bibs");
} @test

analytics_found :: () {
    body := #string JSON
{"BreachMetrics":{"get_details":[],"industry":[[["elec",1],["misc",0]]],
  "passwords_strength":[{"EasyToCrack":0,"PlainText":0,"StrongHash":1,"Unknown":0}],
  "risk":[{"risk_label":"Low","risk_score":3}],
  "xposed_data":[{"children":[]}],"yearwise_details":[{"y2015":1}]},
 "BreachesSummary":{"site":"SweClockers"},
 "ExposedBreaches":{"breaches_details":[{"breach":"SweClockers","industry":"Electronics","xposed_date":"2015","xposed_records":254967}]},
 "ExposedPastes":null,"PasteMetrics":null,"PastesSummary":{"cnt":0,"domain":"","tmpstmp":""}}
JSON;
    fake := Fake.{ replies = .[.{ 200, body }] };
    xon := client_for(*fake);

    result, error := get_breach_analytics(*xon, "a@b.co", token = "t&1");
    defer free_result(*result);

    require_equal(error.kind, .NONE);
    expect(result.found);
    require_equal(result.analytics.exposed_breaches.breaches_details.count, 1);
    expect_equal(result.analytics.exposed_breaches.breaches_details[0].xposed_records, 254967);
    expect_equal(result.analytics.breach_metrics.risk[0].risk_score, 3);
    expect_equal(result.analytics.breach_metrics.passwords_strength[0].strong_hash, 1);
    expect_equal(result.raw, body);
    expect_equal(fake.url, "https://api.xposedornot.com/v1/breach-analytics?email=a%40b.co&token=t%261");
} @test

analytics_not_found :: () {
    fake := Fake.{ replies = .[.{ 200, "{\"BreachMetrics\":null,\"BreachesSummary\":{\"site\":\"\"},\"ExposedBreaches\":null,\"ExposedPastes\":null,\"PasteMetrics\":null,\"PastesSummary\":{\"cnt\":0,\"domain\":\"\",\"tmpstmp\":\"\"}}" }] };
    xon := client_for(*fake);

    result, error := get_breach_analytics(*xon, "a@b.co");
    defer free_result(*result);

    expect_equal(error.kind, .NONE);
    expect(!result.found);
} @test

password_found :: () {
    fake := Fake.{ replies = .[.{ 200, "{\"SearchPassAnon\":{\"anon\":\"808d63ba47\",\"char\":\"D:6;A:0;S:0;L:6\",\"count\":\"11999477\",\"wordlist\":0}}" }] };
    xon := client_for(*fake);

    result, error := check_password(*xon, "123456");
    defer free_result(*result);

    require_equal(error.kind, .NONE);
    expect(result.found);
    expect_equal(result.count, 11999477);
    expect(result.has_characteristics);
    expect_equal(result.characteristics.digits, 6);
    expect_equal(result.characteristics.length, 6);
    expect_equal(fake.url, "https://passwords.xposedornot.com/api/v1/pass/anon/808d63ba47");
} @test

password_not_found :: () {
    fake := Fake.{ replies = .[.{ 404, "{\"Error\":\"Not found\"}" }] };
    xon := client_for(*fake);

    result, error := check_password(*xon, "test");
    defer free_result(*result);

    expect_equal(error.kind, .NONE);
    expect(!result.found);
    expect_equal(result.anon, "1e2e9fc200");
} @test

domain_breaches :: () {
    fake := Fake.{ replies = .[.{ 200, "{\"metrics\":{\"Breaches_Details\":[{\"breach\":\"AerServ\",\"domain\":\"x.com\",\"email\":\"d@x.com\"}],\"Yearly_Metrics\":{\"2014\":1}},\"status\":\"success\"}" }] };

    anonymous := client_for(*fake);
    _, refused := get_domain_breaches(*anonymous);
    expect_equal(refused.kind, .AUTHENTICATION);
    expect_equal(fake.calls, 0);

    xon := client_for(*fake, "secret");
    result, error := get_domain_breaches(*xon);
    defer free_result(*result);

    require_equal(error.kind, .NONE);
    expect_equal(fake.method, "POST");
    expect_equal(fake.url, "https://api.xposedornot.com/v1/domain-breaches/");
    require_equal(result.breaches_details.count, 1);
    expect_equal(result.breaches_details[0].email, "d@x.com");
    year, ok := as_s64(get(*result.yearly_metrics, "2014"));
    expect(ok && year == 1);
} @test

Retry_Case :: struct {
    status: int;
    kind: Xon_Error_Kind;
    calls: int;
}

RETRY_CASES :: Retry_Case.[
    .{ 400, .API, 1 }, .{ 401, .AUTHENTICATION, 1 }, .{ 429, .RATE_LIMITED, 4 }, .{ 503, .SERVER, 4 },
];

statuses :: (status: int, kind: Xon_Error_Kind, calls: int) {
    fake := Fake.{ replies = .[.{ status, "{\"detail\":\"nope\"}" }] };
    xon := client_for(*fake);

    _, error := get_breaches(*xon);

    expect_equal(error.kind, kind);
    expect_equal(error.status, status);
    expect_equal(error.message, "nope");
    expect_equal(fake.calls, calls);
} @test @cases(RETRY_CASES)

transport_failures :: () {
    ok := Xon_Reply.{ 200, "{\"exposedBreaches\":[]}" };

    fake := Fake.{ replies = .[ok], failures = .[.NETWORK, .NETWORK] };
    xon := client_for(*fake);
    _, error := get_breaches(*xon);
    expect_equal(error.kind, .NONE);
    expect_equal(fake.calls, 3);

    slow := Fake.{ replies = .[ok], failures = .[.TIMEOUT] };
    xon = client_for(*slow);
    _, error = get_breaches(*xon);
    expect_equal(error.kind, .TIMEOUT);
    expect_equal(slow.calls, 1);
} @test

not_json :: () {
    fake := Fake.{ replies = .[.{ 200, "<html>captive portal</html>" }] };
    xon := client_for(*fake);

    _, error := get_breaches(*xon);
    expect_equal(error.kind, .DECODE);
} @test

bad_settings :: () {
    fake := Fake.{ replies = .[.{ 200, "{}" }] };

    xon := client_for(*fake);
    xon.base_url = "http://api.xposedornot.com";
    _, error := get_breaches(*xon);
    expect_equal(error.field, "base_url");

    xon = client_for(*fake, "   ");
    expect_equal(validate(*xon).field, "api_key");

    xon = client_for(*fake);
    xon.timeout = 10;
    expect_equal(validate(*xon).field, "timeout");

    xon = client_for(*fake);
    xon.retries = 11;
    expect_equal(validate(*xon).field, "retries");

    expect_equal(fake.calls, 0);
} @test

requests_are_spaced :: () {
    fake := Fake.{ replies = .[.{ 200, "{}" }] };
    xon := client_for(*fake);
    xon.min_request_interval = 100;

    start := current_time_monotonic();
    get_breaches(*xon);
    get_breaches(*xon);
    elapsed := to_milliseconds(current_time_monotonic() - start);

    expect(elapsed >= 99);
} @test

// Inside a scheduler the wait is a fiber sleep, so the caller's deadline can end it.
waiting_respects_deadline :: () {
    Io.io_run(() {
        fake := Fake.{ replies = .[.{ 200, "{}" }] };
        xon := client_for(*fake);
        xon.min_request_interval = 10_000;

        get_breaches(*xon);

        Io.with_deadline(50, #code {
            _, error := get_breaches(*xon);
            expect_equal(error.kind, .TIMEOUT);
        });

        expect_equal(fake.calls, 1);
    });
} @test
