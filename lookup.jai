#import "Basic";
#import "String";


#load "requests.jai";


lookup :: struct {

    username :: (username: string, site: string, e_code: int, m_code: int, errorlogging: bool) -> bool {

        result: bool;

        // Replace the {account} JSON string with the actual account username making the lookup valid

        url := replace(site, "{account}", username);
        defer free(url);

        Io_Run_Data :: struct {
            url: string;
            e_code: int;
            m_code: int;
            result: *bool;
            errorlogging: bool;
        };

        data := Io_Run_Data.{ url = url, e_code = e_code, m_code = m_code, result = *result, errorlogging = errorlogging };

        Io.io_run((data: *Io_Run_Data) {
            group: Io.Wait_Group;
            Io.add(*group);

            job := Fetch_Job.{
                group = *group,
                url = data.url,
                e_code = data.e_code,
                m_code = data.m_code,
                result = data.result,
                errorlogging = data.errorlogging,
            };

            Io.spawn(fetch, job);
            Io.wait(*group);
        }, *data);

        return result;

    }

    email :: (email: string, site: string, e_code: int, m_code: int, errorlogging: bool) -> bool {
        result: bool;

        // Replace the {account} JSON string with the actual account email making the lookup valid

        url := replace(site, "{account}", email);
        defer free(url);

        Io_Run_Data :: struct {
            url: string;
            e_code: int;
            m_code: int;
            result: *bool;
            errorlogging: bool;
        };

        data := Io_Run_Data.{ url = url, e_code = e_code, m_code = m_code, result = *result, errorlogging = errorlogging };

        Io.io_run((data: *Io_Run_Data) {
            group: Io.Wait_Group;
            Io.add(*group);

            job := Fetch_Job.{
                group = *group,
                url = data.url,
                e_code = data.e_code,
                m_code = data.m_code,
                result = data.result,
                errorlogging = data.errorlogging,
            };

            Io.spawn(fetch, job);
            Io.wait(*group);
        }, *data);

        return result;


    }


}
