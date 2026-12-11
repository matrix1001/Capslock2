; Every service depends on this small contract, never on the Notifier UI.
class Reporter {
    Debug(msg) => 0
    Info(msg) => 0
    Warn(msg, context := "") => 0
    Error(msg, context := "") => 0
    Log(level, msg, context := "") => 0
}

class NullReporter extends Reporter {
}
