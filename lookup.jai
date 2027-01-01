Http :: #import "Extensions/Http";
Io :: #import "Extensions/Io";
#import "Extensions/System";
#import,dir "api/XposedOrNot";

WORKERS :: 50;

Search :: struct(Site: Type) {
    sites: [] Site;
    account: string;
    errorlogging: bool;
    worker_count: int;
    group: Io.Wait_Group;
}

Worker_Args :: struct(Site: Type) {
    search: *Search(Site);
    worker_index: int;
    worker_count: int;
}

check_site :: (client: *Http.Client, site: *$Site, account: string, errorlogging: bool) {
    url := replace(site.uri_check, "{account}", account);
    defer free(url);

    response, error := Http.get(client, url);
    if error.kind != .NONE {
        if errorlogging log_error("Request failed for %: %", url, Http.error_text(error));
        return;
    }
    defer Http.close(*response);

    text, read_error := Http.read_text(*response);
    if read_error.kind != .NONE {
        if errorlogging log_error("Failed to read response for %: %", url, Http.error_text(read_error));
        return;
    }
    defer free(text);

    e_string_found := true;
    if site.e_string != "" {
        e_string_found, _ = contains(text, site.e_string);
    }

    m_string_found := true;
    if site.m_string != "" {
        m_string_found, _ = contains(text, site.m_string);
    }

    if response.status == site.e_code && e_string_found {
        print("Found: % | %\n", site.name, url);
    } else if response.status == site.m_code && m_string_found {
        return;
    } else if errorlogging {
        log_error("HTTP % response did not match the expected status and response strings for %", response.status, url);
    }
}

worker :: (args: Worker_Args($Site)) {
    search := args.search;
    client: Http.Client;
    client.timeout = 10_000;

    site_index := args.worker_index;
    while site_index < search.sites.count {
        check_site(*client, *search.sites[site_index], search.account, search.errorlogging);
        site_index += args.worker_count;
    }

    Io.done(*search.group);
}

check_all :: (sites: [] $Site, account: string, errorlogging: bool) {
    search: Search(Site);
    search.sites = sites;
    search.account = account;
    search.errorlogging = errorlogging;

    worker_count := WORKERS;
    if worker_count > sites.count worker_count = sites.count;
    if worker_count == 0 return;

    search.worker_count = worker_count;

    Io.io_run((search: *Search(Site)) {
        Io.add(*search.group, search.worker_count);

        for worker_index: 0..search.worker_count - 1 {
            args: Worker_Args(Site);
            args.search = search;
            args.worker_index = worker_index;
            args.worker_count = search.worker_count;
            Io.spawn((args: Worker_Args(Site)) {
                worker(args);
            }, args);
        }

        Io.wait(*search.group);
    }, *search);
}

// Checks an email against the XposedOrNot breach database.
check_breach :: (email: string) {
    xon: XposedOrNot;
    xon.api_key = environment_variable("XON_API_KEY"); // unset: the free API

    result, error := check_email(*xon, email);
    if error.kind != .NONE {
        print("XposedOrNot error: %\n", error_text(error));
        return;
    }
    defer free_result(*result);

    if !result.found {
        print("XposedOrNot: no known breach.\n");
        return;
    }

    print("XposedOrNot: found in % breaches:\n", result.breaches.count);
    for result.breaches print("  %\n", it);
}
