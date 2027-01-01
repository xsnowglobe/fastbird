// A small command-line front end.
//
//     jacket run examples/xon.jai -- email <address>
//     jacket run examples/xon.jai -- analytics <address>
//     jacket run examples/xon.jai -- breaches [domain]
//     echo 'hunter2' | jacket run examples/xon.jai -- password
//     XON_API_KEY=... jacket run examples/xon.jai -- domains

#import "Basic";
#import "Extensions/System";
Files :: #import "Extensions/File";
#import,dir "..";

main :: () {
    args := get_command_line_arguments();
    command := ifx args.count > 1 then args[1] else "";
    value := ifx args.count > 2 then args[2] else "";

    xon: XposedOrNot;
    xon.api_key = environment_variable("XON_API_KEY"); // unset: the free API

    if command == {
        case "email";
            result, error := check_email(*xon, value);
            if report(error) return;
            defer free_result(*result);

            if !result.found {
                print("Not found in any known breach.\n");
                return;
            }

            print("Found in % breaches:\n", result.breaches.count);
            for result.breaches print("  %\n", it);

        case "analytics";
            result, error := get_breach_analytics(*xon, value);
            if report(error) return;
            defer free_result(*result);

            if !result.found {
                print("Not found in any known breach.\n");
                return;
            }

            for result.analytics.exposed_breaches.breaches_details {
                print("% (%): %\n", it.breach, it.xposed_date, it.xposed_data);
            }

        case "breaches";
            list, error := get_breaches(*xon, domain = value);
            if report(error) return;
            defer free_result(*list);

            for list print("% (%): % records\n", it.breach_id, it.domain, it.exposed_records);

        case "password";
            // Read from stdin, so it stays out of the shell history and the process list.
            stdin, _ := Files.standard_input();
            password, ok := Files.read_line(*stdin);
            if !ok {
                print("Send the password on standard input.\n");
                exit(1);
            }

            result, error := check_password(*xon, password);
            if report(error) return;
            defer free_result(*result);

            if result.found print("Exposed % times. Do not use this password.\n", result.count);
            else print("Not found in known breaches.\n");

        case "domains";
            result, error := get_domain_breaches(*xon);
            if report(error) return;
            defer free_result(*result);

            for result.breaches_details print("% (%)\n", it.email, it.breach);

        case;
            print("usage: xon email|analytics <address> | breaches [domain] | password | domains\n");
            exit(2);
    }
}

// Prints a failure and sets the exit status.
report :: (error: Xon_Error) -> bool {
    if error.kind == .NONE return false;

    print("%\n", error_text(error));
    exit(1);

    return true;
}
