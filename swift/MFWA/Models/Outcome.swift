import Foundation

// MARK: - Outcome Categories

enum OutcomeCategory: String, Codable, CaseIterable, Sendable {
    case security
    case telemetry
    case privacy
    case network
    case inspection
    case emergency
    case server
    case apps
    case scheduled
    case vpn
    case location
    case services
}

// MARK: - Outcome

/// A compound firewall action that maps to one or more PF/ALF/proxy steps.
/// Loaded from YAML outcome definitions.
struct Outcome: Identifiable, Codable, Sendable {
    var id: String { "\(category.rawValue).\(subcategory).\(name)" }

    let name: String
    let icon: String
    let category: OutcomeCategory
    let subcategory: String
    let risk: RiskLevel
    let reversible: Bool
    let description: String
    let warning: String?
    let defaultPolicy: DefaultPolicy
    let options: [OutcomeOption]?
    let parameters: [OutcomeParameter]?
    let steps: [OutcomeStep]

    enum CodingKeys: String, CodingKey {
        case name, icon, category, subcategory, risk, reversible, description
        case warning
        case defaultPolicy = "default_policy"
        case options, parameters, steps
    }
}

// MARK: - Default Policy

enum DefaultPolicy: String, Codable, Sendable {
    case open       // Apply without asking
    case ask        // Show notification, auto-block after timer
    case restricted // Require explicit approval
}

// MARK: - Outcome Options

/// A user-tweakable option within an outcome (toggle, slider, picker).
struct OutcomeOption: Identifiable, Codable, Sendable {
    var id: String { key }

    let key: String
    let label: String
    let type: OptionType
    let `default`: OptionDefault
    let description: String?
    let options: [PickerChoice]?

    enum CodingKeys: String, CodingKey {
        case key, label, type
        case `default` = "default"
        case description, options
    }
}

enum OptionType: String, Codable, Sendable {
    case toggle
    case slider
    case picker
}

/// Flexible default value — can be bool, int, float, or string.
enum OptionDefault: Codable, Sendable {
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let b = try? container.decode(Bool.self) {
            self = .bool(b)
        } else if let i = try? container.decode(Int.self) {
            self = .int(i)
        } else if let d = try? container.decode(Double.self) {
            self = .double(d)
        } else {
            self = .string(try container.decode(String.self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .bool(let v): try container.encode(v)
        case .int(let v): try container.encode(v)
        case .double(let v): try container.encode(v)
        case .string(let v): try container.encode(v)
        }
    }

    var boolValue: Bool {
        if case .bool(let v) = self { return v }
        return false
    }

    var stringValue: String {
        switch self {
        case .bool(let v): return String(v)
        case .int(let v): return String(v)
        case .double(let v): return String(v)
        case .string(let v): return v
        }
    }
}

struct PickerChoice: Identifiable, Codable, Sendable {
    var id: String { value }
    let value: String
    let label: String
    let description: String?
}

// MARK: - Outcome Parameters

/// A user-provided input required at execution time (e.g. domain name, app path).
struct OutcomeParameter: Identifiable, Codable, Sendable {
    var id: String { name }

    let name: String
    let type: ParameterType
    let label: String
    let `default`: String?
    let options: [PickerChoice]?

    enum CodingKeys: String, CodingKey {
        case name, type, label
        case `default` = "default"
        case options
    }
}

enum ParameterType: String, Codable, Sendable {
    case textInput = "text_input"
    case picker
    case toggle
    case appPicker = "app_picker"
}

// MARK: - Outcome Steps

/// A single step in an outcome execution sequence.
/// Steps reference the type of engine action to perform.
struct OutcomeStep: Codable, Sendable {
    let type: String
    let extra: [String: StepValue]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        var type = ""
        var extra: [String: StepValue] = [:]

        for key in container.allKeys {
            if key.stringValue == "type" {
                type = try container.decode(String.self, forKey: key)
            } else {
                if let boolVal = try? container.decode(Bool.self, forKey: key) {
                    extra[key.stringValue] = .bool(boolVal)
                } else if let intVal = try? container.decode(Int.self, forKey: key) {
                    extra[key.stringValue] = .int(intVal)
                } else if let strVal = try? container.decode(String.self, forKey: key) {
                    extra[key.stringValue] = .string(strVal)
                } else if let arrVal = try? container.decode([String].self, forKey: key) {
                    extra[key.stringValue] = .array(arrVal)
                }
            }
        }

        self.type = type
        self.extra = extra
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicCodingKey.self)
        try container.encode(type, forKey: DynamicCodingKey(stringValue: "type"))
        for (key, value) in extra {
            let codingKey = DynamicCodingKey(stringValue: key)
            switch value {
            case .bool(let v): try container.encode(v, forKey: codingKey)
            case .int(let v): try container.encode(v, forKey: codingKey)
            case .string(let v): try container.encode(v, forKey: codingKey)
            case .array(let v): try container.encode(v, forKey: codingKey)
            }
        }
    }
}

enum StepValue: Codable, Sendable {
    case bool(Bool)
    case int(Int)
    case string(String)
    case array([String])
}

// MARK: - Dynamic Coding Key

struct DynamicCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int?

    init(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    init?(intValue: Int) {
        self.stringValue = String(intValue)
        self.intValue = intValue
    }
}
