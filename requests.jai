#import "Curl";

curl_init :: () {
    curl_global_init(0);    
}

curl_cleanup :: (easy: *CURL) {
    if easy != null curl_easy_cleanup(easy);
}

curl_defer_cleanup :: (easy: *CURL) {
    defer curl_easy_cleanup(easy);
}

request_url :: (easy: *CURL, url: string) -> CURLcode {
    set_code := curl_easy_setopt(easy, .URL, temp_c_string(url));
    if set_code != .OK return set_code;

    return curl_easy_perform(easy);
}

