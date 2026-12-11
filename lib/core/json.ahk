; Thin facade so callers do not depend on the vendored Jxon names.
class Json {
    static Parse(text) {
        try {
            value := Jxon_Load(&text)
            return {Ok: true, Value: value, Failure: ""}
        } catch as e {
            return {Ok: false, Value: "", Failure: Failure("parse", e.Message, "json")}
        }
    }

    static Stringify(value, indent := "") {
        try
            return {Ok: true, Value: Jxon_Dump(value, indent), Failure: ""}
        catch as e
            return {Ok: false, Value: "", Failure: Failure("parse", e.Message, "json")}
    }
}
