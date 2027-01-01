#import "Basic";
#import "String";

#load "lookup.jai";
#load "json/sites.jai";
#load "json/email.jai";


main :: () {

    errorlogging := false;

    args := get_command_line_arguments();

    email: string = "";
    username: string = "";

    i := 1; // args[0] is the program name


    // Argument parsing

    while i < args.count {
        arg := args[i];

        if arg == "--username" {
            if i + 1 >= args.count {
                log_error("Error: --username needs a valid username!");
                return;
            }


            username = args[i + 1];

            // Skip the username value; it is not another flag.

            i += 1;
        } else if arg == "--email" {
            if i + 1 >= args.count {
                log_error("Error: --email needs an email address");
                return;
            }

            email = args[i + 1];

            // Skip the email value; it is not another flag.

            i += 1;

            // Enables console error logging for HTTP requests. Useful for debugging.


        } else if arg == "--errorlogs" {
            errorlogging = true;
        } else {
            log_error("Unknown argument: %", arg);
            return;
        }

        i += 1;
    }

    if email != "" {
        print("Email search requested for: %\n", email);
        check_all(EMAIL_SITES, email, errorlogging);
        check_breach(email);
    }

    if username != "" {
        print("Username search requested for: %\n", username);
        check_all(SITES, username, errorlogging);
    }
}
