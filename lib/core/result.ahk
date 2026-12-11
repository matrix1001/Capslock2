; Expected failures travel as values; unexpected errors keep throwing.
class Failure {
    Code := ""
    Message := ""
    Context := ""
    Retryable := false

    __New(code, message, context := "", retryable := false) {
        this.Code := code
        this.Message := message
        this.Context := context
        this.Retryable := retryable
    }
}

class Result {
    Ok := false
    Value := ""
    Failure := ""

    static Success(value := "") {
        r := Result()
        r.Ok := true
        r.Value := value
        return r
    }

    static Fail(failure) {
        r := Result()
        r.Failure := failure
        return r
    }

    static FailWith(code, message, context := "", retryable := false) {
        return Result.Fail(Failure(code, message, context, retryable))
    }
}
