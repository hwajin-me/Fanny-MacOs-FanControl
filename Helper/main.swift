//
//  main.swift
//  Fan Control Helper CLI
//

import Foundation

func printHelp() {
    let help = """
    SMC Fan Control Helper CLI
    Usage:
      smc-helper get
      smc-helper set <fanId> <mode> [<speed>]   (mode: 0 = auto, 1 = manual; speed in RPM)
      smc-helper reset
    """
    print(help)
}

func getStatus() {
    guard let status = SystemStatusReader.read(from: SMC.shared) else {
        print("{}")
        return
    }

    if let jsonData = try? JSONEncoder().encode(status),
       let jsonString = String(data: jsonData, encoding: .utf8) {
        print(jsonString)
    } else {
        print("{}")
    }
}

/// Returns a fan to automatic control. Other fans that the user set to manual keep
/// their mode; only when none is left does macOS get back control completely, which
/// also releases Ftst on Apple Silicon.
@discardableResult
func rollBack(_ fanId: Int, smc: SMC) -> Bool {
    // Hand everything back only when every other fan is known to be automatic. An
    // unreadable count or mode must not stop a fan that another command controls.
    guard let count = SystemStatusReader.count(smc.getValue("FNum")) else {
        return smc.setFanMode(fanId, mode: .automatic)
    }
    // Older Intel Macs report forced fans only through the FS! mask.
    let mask = smc.getValue("FS! ")
    let othersAutomatic = (0..<count).allSatisfy { index in
        guard index != fanId else { return true }
        let mode = smc.getValue(smc.fanModeKey(index))
        if mode == nil && mask == nil { return false }
        return SystemStatusReader.fanMode(index: index, mode: mode, forcedMask: mask) != 1
    }
    return othersAutomatic ? smc.resetFanControl() : smc.setFanMode(fanId, mode: .automatic)
}

func setFan(fanId: Int, mode: Int, speed: Int?) {
    let smc = SMC.shared
    
    if mode == 0 {
        // Automatic mode. The last manual fan returns control completely, which also
        // releases Ftst on Apple Silicon; otherwise macOS would not take the fans back.
        let success = rollBack(fanId, smc: smc)
        if success {
            print("SUCCESS: Fan \(fanId) set to Automatic")
        } else {
            print("ERROR: Failed to set Fan \(fanId) to Automatic")
            exit(1)
        }
    } else if mode == 1 {
        // Manual mode
        guard let targetSpeed = speed else {
            print("ERROR: Speed in RPM is required for manual mode")
            exit(1)
        }
        
        // A fan that macOS controlled until now may be taken back right after the write.
        let wasForced = smc.getValue(smc.fanModeKey(fanId)) == 1

        // 1. Set mode to forced
        let modeSuccess = smc.setFanMode(fanId, mode: .forced)
        guard modeSuccess else {
            rollBack(fanId, smc: smc)
            print("ERROR: Failed to set Fan \(fanId) mode to Manual")
            exit(1)
        }
        
        // 2. Set speed
        let speedSuccess = smc.setFanSpeed(fanId, speed: targetSpeed)
            && (wasForced || smc.holdForcedMode(fanId, speed: targetSpeed))
        if speedSuccess {
            print("SUCCESS: Fan \(fanId) set to Manual (\(targetSpeed) RPM)")
        } else {
            rollBack(fanId, smc: smc)
            print("ERROR: Failed to set Fan \(fanId) speed to \(targetSpeed) RPM")
            exit(1)
        }
    } else {
        print("ERROR: Invalid mode. Use 0 for auto, 1 for manual.")
        exit(1)
    }
}

func main() {
    let args = CommandLine.arguments
    guard args.count > 1 else {
        printHelp()
        return
    }
    
    let cmd = args[1].lowercased()
    
    switch cmd {
    case "get":
        getStatus()
    case "set":
        guard args.count >= 4 else {
            print("ERROR: Missing arguments for 'set'")
            printHelp()
            exit(1)
        }
        guard let fanId = Int(args[2]), let mode = Int(args[3]) else {
            print("ERROR: Invalid fanId or mode")
            exit(1)
        }
        // This runs as root and any local user can invoke it, so only accept
        // fans that exist and nonnegative speeds (setFanSpeed clamps to min/max).
        guard let count = SMC.shared.getValue("FNum"), count.isFinite, (0...10).contains(count) else {
            print("ERROR: Invalid fan count")
            exit(1)
        }
        let fanCount = Int(count)
        guard (0..<fanCount).contains(fanId) else {
            print("ERROR: Invalid fanId \(fanId); this Mac has \(fanCount) fan(s)")
            exit(1)
        }
        let speed = args.count > 4 ? Int(args[4]) : nil
        if let speed, speed < 0 {
            print("ERROR: Speed must be a nonnegative RPM value")
            exit(1)
        }
        setFan(fanId: fanId, mode: mode, speed: speed)
    case "reset":
        let success = SMC.shared.resetFanControl()
        if success {
            print("SUCCESS: Reset fan controls")
        } else {
            print("ERROR: Failed to reset fan controls")
            exit(1)
        }
    default:
        print("ERROR: Unknown command '\(cmd)'")
        printHelp()
        exit(1)
    }
}

main()
