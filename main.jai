#import "Basic";
#import "POSIX";
#import "String";

#load "lookup.jai";
#load "json/sites.jai";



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
                fprintf(stderr, "Error: --username needs a valid username!\n");
                return;
            }


            username = args[i + 1];

            // Skip the username value; it is not another flag.

            i += 1; 
        } else if arg == "--email" {
            if i + 1 >= args.count {
                fprintf(stderr, "Error: --email needs an email address\n");
                return;
            }

            email = args[i + 1];

            // Skip the email value; it is not another flag.

            i += 1; 
        } else {
            fprintf(stderr, "Unknown argument: %\n", arg);
            return;
        }

        i += 1;
    }

    if email != "" {
        print("Email search requested for: %\n", email);
        //lookup.email(email);
    }

    if username != "" {
        print("Username search requested for: %\n", username);
        for * site : SITES {
            if lookup.username(username, site.uri_check, site.e_code, site.m_code, errorlogging){
                fulladdress := replace(site.uri_check, "{account}", username);
                defer free(fulladdress);
                print("Found username for % on site: % | %\n", username, site.name, fulladdress);
            }
        }
        

    }

}
