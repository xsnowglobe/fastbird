#import "POSIX";

Http :: #import "Extensions/Http";
Io :: #import "Extensions/Io";


Fetch_Job :: struct {
    group: *Io.Wait_Group;
    url: string;
    e_code: int;
    m_code: int;
    result: *bool;
    errorlogging: bool;
}

// Checks HTTP return codes

http_return :: (job: Fetch_Job) -> int, bool {
    client: Http.Client;
    response, error := Http.get(*client, job.url);
    if error.kind != .NONE {
        if job.errorlogging {
        fprintf(stderr, "Request failed: %\n", Http.error_text(error));
        }
        return 0, false;
    }
    defer Http.close(*response);

    status := response.status;
    if status == job.e_code {
        //print("Site returned 404: %\n", job.url);
        return status, true;
        
    }

    if status != job.e_code {
        if job.errorlogging {
        fprintf(stderr, "HTTP % did not match expected e_code % for %\n", status, job.e_code, job.url);
        }
        return status, false;
    }

    if status != job.m_code {
        if job.errorlogging {
        fprintf(stderr, "HTTP % did not match expected m_code % for %\n", status, job.m_code, job.url);
        }
        return status, false;
    }

    text, read_error := Http.read_text(*response);
    if read_error.kind != .NONE {
        if job.errorlogging {
        fprintf(stderr, "Failed to read response: %\n", Http.error_text(read_error));
        }
        return status, false;
    }

    defer free(text);
    //print("Fetched % (% bytes)\n", job.url, text.count);
    return status, true;
}

fetch :: (job: Fetch_Job) {
    defer Io.done(job.group);

    status, found := http_return(job);
    job.result.* = found;

    if !found && status == job.m_code {
        //print("Site returned not-found code %: %\n", status, job.url);
    }
}

