class AdapterDescriptor {
    Name := ""
    Fn := ""
    MinArgs := 0
    MaxArgs := 0
    Help := ""
    Group := "General"

    __New(name, fn, minArgs, maxArgs, help := "", group := "General") {
        this.Name := name
        this.Fn := fn
        this.MinArgs := minArgs
        this.MaxArgs := maxArgs
        this.Help := help
        this.Group := group
    }

    Call(args) {
        return this.Fn.Call(args)
    }
}

class AdapterRegistry {
    _byLower := Map()

    Register(name, fn, minArgs, maxArgs, help := "", group := "General") {
        if not RegExMatch(name, "^[A-Za-z_]\w*$")
            throw Error("Invalid adapter name: " . name)
        lower := StrLower(name)
        if this._byLower.Has(lower)
            throw Error("Duplicate adapter: " . name)
        this._byLower[lower] := AdapterDescriptor(name, fn, minArgs, maxArgs, help, group)
        return this._byLower[lower]
    }

    Get(name) {
        lower := StrLower(name)
        return this._byLower.Has(lower) ? this._byLower[lower] : ""
    }

    Has(name) => this.Get(name) != ""

    Names() {
        names := []
        for lower, descriptor in this._byLower
            names.Push(descriptor.Name)
        if names.Length > 1 {
            loop names.Length - 1 {
                i := A_Index + 1
                value := names[i]
                j := i - 1
                while j >= 1 and StrCompare(StrLower(names[j]), StrLower(value)) > 0 {
                    names[j + 1] := names[j]
                    j -= 1
                }
                names[j + 1] := value
            }
        }
        return names
    }

    Validate(expr) {
        descriptor := this.Get(expr.Name)
        if not IsObject(descriptor) {
            suggestion := this.Suggest(expr.Name)
            message := Strings.T("未知适配器 '") . expr.Name . "'"
            if (suggestion != "")
                message .= Strings.T("（是不是 '") . suggestion . Strings.T("'？）")
            return {Ok: false, Descriptor: "", Failure: Failure("unknown", message, "adapter")}
        }
        count := expr.Args.Length
        if (count < descriptor.MinArgs or count > descriptor.MaxArgs) {
            if (descriptor.MinArgs = descriptor.MaxArgs)
                expected := descriptor.MinArgs
            else
                expected := descriptor.MinArgs . "-" . descriptor.MaxArgs
            return {Ok: false, Descriptor: descriptor, Failure: Failure("arity", Format(Strings.T("{} 需要 {} 个参数，实际 {} 个"), descriptor.Name, expected, count), "adapter")}
        }
        return {Ok: true, Descriptor: descriptor, Failure: ""}
    }

    Suggest(name) {
        lower := StrLower(name)
        limit := StrLen(lower) <= 3 ? 2 : 3
        best := ""
        bestDistance := limit + 1
        for candidate, descriptor in this._byLower {
            distance := AdapterRegistry.Distance(lower, candidate)
            if (distance < bestDistance) {
                bestDistance := distance
                best := descriptor.Name
            }
        }
        return bestDistance <= limit ? best : ""
    }

    static Distance(a, b) {
        lenA := StrLen(a)
        lenB := StrLen(b)
        if (lenA = 0)
            return lenB
        if (lenB = 0)
            return lenA
        prev := []
        loop lenB + 1
            prev.Push(A_Index - 1)
        loop lenA {
            i := A_Index
            cur := [i]
            loop lenB {
                j := A_Index
                cost := (SubStr(a, i, 1) = SubStr(b, j, 1)) ? 0 : 1
                above := cur[j] + 1
                left := prev[j + 1] + 1
                diagonal := prev[j] + cost
                cur.Push(Min(above, Min(left, diagonal)))
            }
            prev := cur
        }
        return prev[lenB + 1]
    }
}
