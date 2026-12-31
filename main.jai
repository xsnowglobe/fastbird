#import "Basic";
#import "POSIX";
#load "lookup.jai";
#load "requests.jai";



main :: () {
    curl_init();
    args := get_command_line_arguments();

    email: string = "";
    username: string = "";

    i := 1; // args[0] is the program name

    while i < args.count {
        arg := args[i];

        if arg == "--username" {
            if i + 1 >= args.count {
                fprintf(stderr, "Error: --username needs a valid username!\n");
                return;
            }


            username = args[i + 1];
            i += 1; // Skip the username value; it is not another flag.
        } else if arg == "--email" {
            if i + 1 >= args.count {
                fprintf(stderr, "Error: --email needs an email address\n");
                return;
            }

            email = args[i + 1];
            i += 1; // Skip the email value; it is not another flag.
        } else {
            fprintf(stderr, "Unknown argument: %\n", arg);
            return;
        }

        i += 1;
    }

    if email != "" {
        print("Email search requested for: %\n", email);
        lookup.email(email);
    }

    if username != "" {
        print("Username search requested for: %\n", username);
        lookup.username(username);

    }

}
