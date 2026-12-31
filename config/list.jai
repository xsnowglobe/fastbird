#import "Basic";
#import "POSIX";

USERNAME_LIST :: struct {
    URL :: "https://raw.githubusercontent.com/WebBreacher/WhatsMyName/main/wmn-data.json";

    FILENAME  := "wmn-data.json";
    FILEPATH: string;

    init_filepath :: (list: *USERNAME_LIST) -> bool {
        cwd: [4096]u8;

        if (getcwd(cwd, size_of(cwd)) == null) {
            perror("getcwd");
            return false;
        }

        list.FILEPATH = tprint("%/%", to_string(cwd), list.FILENAME);
        return true;
    }
}

EMAIL_LIST :: struct {
    FILENAME := "email-data.json";
    FILEPATH: string;

    init_filepath :: (list: *EMAIL_LIST) -> bool {
        cwd: [4096]u8;

        if (getcwd(cwd, size_of(cwd)) == null) {
            perror("getcwd");
            return false;
        }

        list.FILEPATH = tprint("%/%", to_string(cwd), list.FILENAME);
        return true;
    }
}