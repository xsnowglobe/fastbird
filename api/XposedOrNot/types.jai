// Field names are Jai style; `@json(rename=...)` gives the name the API uses.
// A field the API leaves out, or sends as null, keeps its default.

// An entry of /v1/breaches.
Breach :: struct {
    breach_id: string; @json(rename=breachID)
    breached_date: string; @json(rename=breachedDate)
    added_date: string; @json(rename=addedDate)
    domain: string;
    industry: string;
    logo: string;
    password_risk: string; @json(rename=passwordRisk)
    searchable: bool;
    sensitive: bool;
    verified: bool;
    exposed_data: [] string; @json(rename=exposedData)
    exposed_records: s64; @json(rename=exposedRecords)
    exposure_description: string; @json(rename=exposureDescription)
    reference_url: string; @json(rename=referenceURL)
}

// A breach as the Plus API describes it.
Breach_Info :: struct {
    breach_id: string;
    breached_date: string;
    logo: string;
    password_risk: string;
    searchable: string; // "Yes" or "No"
    xposed_data: string; // separated by ';'
    xposed_records: s64;
    xposure_desc: string;
    domain: string;
    seniority: string;
}

Email_Check :: struct {
    email: string;
    found: bool;
    breaches: [..] string; // breach names
    details: [] Breach_Info; // only with an api_key
}

// An entry of /v1/breach-analytics.
Breach_Details :: struct {
    breach: string;
    details: string;
    domain: string;
    industry: string;
    logo: string;
    password_risk: string;
    references: string;
    searchable: string;
    verified: string;
    xposed_data: string;
    xposed_date: string;
    xposed_records: s64;
    added: string;
}

Exposed_Breaches :: struct {
    breaches_details: [] Breach_Details;
}

Breaches_Summary :: struct {
    site: string; // separated by ';'
}

Password_Strength :: struct {
    easy_to_crack: int; @json(rename=EasyToCrack)
    plain_text: int; @json(rename=PlainText)
    strong_hash: int; @json(rename=StrongHash)
    unknown: int; @json(rename=Unknown)
}

Risk_Assessment :: struct {
    risk_label: string;
    risk_score: int;
}

// The irregular parts are trees: read them with `get`, `at` and `as_s64` from Extensions/Json.
Breach_Metrics :: struct {
    industry: Json_Value;
    passwords_strength: [] Password_Strength;
    risk: [] Risk_Assessment;
    xposed_data: Json_Value;
    yearwise_details: Json_Value;
    get_details: Json_Value;
}

Pastes_Summary :: struct {
    cnt: int;
    domain: string;
    tmpstmp: string;
}

Analytics :: struct {
    exposed_breaches: Exposed_Breaches; @json(rename=ExposedBreaches)
    breaches_summary: Breaches_Summary; @json(rename=BreachesSummary)
    breach_metrics: Breach_Metrics; @json(rename=BreachMetrics)
    pastes_summary: Pastes_Summary; @json(rename=PastesSummary)
    exposed_pastes: Json_Value; @json(rename=ExposedPastes)
    paste_metrics: Json_Value; @json(rename=PasteMetrics)
}

Breach_Analytics :: struct {
    email: string;
    found: bool;
    analytics: Analytics;
    raw: string; // the body as sent, for anything `analytics` does not name; empty after a 404
}

Password_Characteristics :: struct {
    digits: int;
    alphabets: int;
    special: int;
    length: int;
}

Password_Check :: struct {
    anon: string; // the hash prefix that was looked up
    found: bool;
    count: s64;
    has_characteristics: bool;
    characteristics: Password_Characteristics;
}

Domain_Breach :: struct {
    email: string;
    domain: string;
    breach: string;
}

Domain_Metrics :: struct {
    breaches_details: [] Domain_Breach; @json(rename=Breaches_Details)
    yearly_metrics: Json_Value; @json(rename=Yearly_Metrics)
    domain_summary: Json_Value; @json(rename=Domain_Summary)
    breach_summary: Json_Value; @json(rename=Breach_Summary)
    top10_breaches: Json_Value; @json(rename=Top10_Breaches)
    detailed_breach_info: Json_Value; @json(rename=Detailed_Breach_Info)
}

Domain_Breaches :: struct {
    status: string;
    using metrics: Domain_Metrics; // so that `result.breaches_details` works
}

free_result :: (result: *Email_Check) {
    free(result.email);
    for result.breaches free(it);
    array_reset(*result.breaches);
    free_json(*result.details);
    result.* = .{};
}

free_result :: (result: *Breach_Analytics) {
    free(result.email);
    free(result.raw);
    free_json(*result.analytics);
    result.* = .{};
}

free_result :: (result: *Password_Check) {
    free(result.anon);
    result.* = .{};
}

free_result :: (result: *Domain_Breaches) {
    free_json(result);
}

// For the array `get_breaches` returns.
free_result :: (breaches: *[] Breach) {
    free_json(breaches);
}
