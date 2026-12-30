import Foundation
import SQLite3
@testable import WBatteryShared

enum Fixtures {
    static let utc8 = TimeZone(secondsFromGMT: 8 * 3600)!

    static func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc8
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    static func sqlString(_ value: String?) -> String {
        guard let value else { return "NULL" }
        return "'" + value.replacingOccurrences(of: "'", with: "''") + "'"
    }

    static func makeTemporaryDirectory(_ name: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("wbattery-tests-\(name)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    // MARK: - 旧库夹具

    /// 构造与样本同构的 13 表 SQLite。useWAL 为 true 时保留未 checkpoint 的 -wal 以验证合并逻辑。
    static func makeLegacyDatabase(
        in directory: URL,
        useWAL: Bool = true,
        includeUnknownColumn: Bool = false
    ) throws -> (sqlite: URL, wal: URL?, shm: URL?) {
        let workDirectory = directory.appendingPathComponent("work", isDirectory: true)
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        let workURL = workDirectory.appendingPathComponent("BatteryData.sqlite")

        let database = try SQLiteDatabase(path: workURL.path, flags: SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE)
        try database.execute("PRAGMA journal_mode=\(useWAL ? "WAL" : "DELETE");")
        try database.execute("PRAGMA user_version=19;")
        try createSchema(database)
        try insertRows(database, includeUnknownColumn: includeUnknownColumn)

        let destination = directory.appendingPathComponent("out", isDirectory: true)
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        let sqliteURL = destination.appendingPathComponent("BatteryData.sqlite")
        let walURL = destination.appendingPathComponent("BatteryData.sqlite-wal")
        let shmURL = destination.appendingPathComponent("BatteryData.sqlite-shm")
        let fileManager = FileManager.default
        try? fileManager.removeItem(at: sqliteURL)
        try fileManager.copyItem(at: workURL, to: sqliteURL)

        var copiedWAL: URL?
        var copiedSHM: URL?
        if useWAL {
            let sourceWAL = URL(fileURLWithPath: workURL.path + "-wal")
            let sourceSHM = URL(fileURLWithPath: workURL.path + "-shm")
            if fileManager.fileExists(atPath: sourceWAL.path) {
                try fileManager.copyItem(at: sourceWAL, to: walURL)
                copiedWAL = walURL
            }
            if fileManager.fileExists(atPath: sourceSHM.path) {
                try fileManager.copyItem(at: sourceSHM, to: shmURL)
                copiedSHM = shmURL
            }
        }
        // 关闭工作库（WAL 模式下关闭时 checkpoint 的是工作目录副本，不影响已拷贝的文件）
        _ = database
        return (sqliteURL, copiedWAL, copiedSHM)
    }

    private static func createSchema(_ db: SQLiteDatabase) throws {
        try db.execute("""
        CREATE TABLE battery_data (
            id INTEGER PRIMARY KEY, file_name TEXT UNIQUE, nominal_charge_capacity REAL, ncc_min REAL,
            average_temperature REAL, cycle_count INTEGER, total_operating_time REAL, system_version TEXT,
            analysis_date TEXT, maximum_temperature REAL, is_authentic_accessory INTEGER, file_url TEXT,
            file_md5 TEXT, hardware_identifier TEXT, device_model_name TEXT, device_id TEXT,
            source_device_key TEXT, maximum_capacity_percent REAL, original_battery_status INTEGER,
            battery_serial_changed INTEGER, battery_service_flags INTEGER, service_option INTEGER,
            daily_min_soc REAL, raw_line TEXT, batteryxxdata TEXT, health_percentage REAL,
            battery_reset_pending INTEGER, product_sku_suffix TEXT, product_market TEXT,
            resolved_design_capacity REAL, capacity_profile_version TEXT, capacity_profile_source TEXT,
            model_identity_source TEXT, has_endurance_analysis INTEGER
        );
        """)
        try db.execute("""
        CREATE TABLE watch_battery_data (
            id INTEGER PRIMARY KEY, file_name TEXT UNIQUE, file_url TEXT, file_md5 TEXT, analysis_date TEXT,
            nominal_charge_capacity REAL, ncc_min REAL, average_temperature REAL, cycle_count INTEGER,
            total_operating_time REAL, system_version TEXT, maximum_temperature REAL, hardware_identifier TEXT,
            device_model_name TEXT, device_id TEXT, maximum_capacity_percent REAL, original_battery_status INTEGER,
            battery_serial_changed INTEGER, battery_service_flags INTEGER, service_option INTEGER,
            daily_min_soc REAL, raw_line TEXT, batteryxxdata TEXT, health_percentage REAL
        );
        """)
        try db.execute("""
        CREATE TABLE endurance_analysis (
            id INTEGER PRIMARY KEY, file_name TEXT UNIQUE, analysis_date TEXT, created_at TEXT, updated_at TEXT,
            score INTEGER, grade TEXT, brief_description TEXT, reason_summary TEXT, reason_items_json TEXT,
            is_score_available INTEGER, screen_on_unplugged_hours REAL, screen_on_charging_hours REAL,
            total_screen_on_hours REAL, screen_on_display_text TEXT, total_duration_hours REAL,
            standby_unplugged_hours REAL, background_unplugged_hours REAL, deep_standby_unplugged_hours REAL,
            screen_off_charging_hours REAL, plugged_idle_hours REAL, charging_hours_total REAL,
            screen_on_unplugged_power_index REAL, standby_power_index REAL, background_power_index REAL,
            deep_standby_power_index REAL, screen_off_charging_power_index REAL, screen_on_charging_power_index REAL,
            plugged_idle_power_index REAL, wifi_primary_seconds REAL, cellular_primary_seconds REAL,
            unknown_primary_seconds REAL, has_primary_network_metrics INTEGER, bluetooth_connected_hours REAL,
            has_bluetooth_metrics INTEGER, low_power_on_hours REAL, low_power_toggle_count INTEGER,
            optimized_charging_enabled INTEGER, optimized_charging_engaged_count INTEGER,
            optimized_charging_idle_hours REAL, smart_charging_enabled INTEGER,
            smart_charging_engaged_count INTEGER, smart_charging_charge_limited INTEGER,
            wireless_screen_on_seconds REAL, wireless_screen_off_seconds REAL, wireless_total_seconds REAL,
            has_wireless_usage_metrics INTEGER, unplugged_total_duration_seconds REAL, unplugged_count INTEGER,
            has_unplugged_metrics INTEGER, top_category1 TEXT, top_category2 TEXT, top_category3 TEXT,
            high_engagement_category1 TEXT, high_engagement_category2 TEXT, total_charge_in_energy REAL,
            total_discharge_energy REAL, background_wake_event_count INTEGER, screen_on_state_change_count INTEGER,
            slow_charging_reason_code INTEGER, has_slow_charging INTEGER, source_kind TEXT
        );
        """)
        try db.execute("""
        CREATE TABLE bt_xuhang (
            id INTEGER PRIMARY KEY, file_name TEXT UNIQUE, analysis_date TEXT, screen_on_unplugged_hours REAL,
            payload TEXT, source_kind TEXT, updated_at TEXT
        );
        """)
        try db.execute("""
        CREATE TABLE watch_endurance_analysis (
            id INTEGER PRIMARY KEY, file_name TEXT UNIQUE, analysis_date TEXT, created_at TEXT, updated_at TEXT,
            os_version TEXT, unplugged_duration_seconds REAL, screen_on_seconds REAL, screen_on_count INTEGER,
            wrist_active_seconds REAL, background_wake_seconds REAL, deep_standby_seconds REAL,
            magnetic_charging_seconds REAL, bluetooth_connected_seconds REAL, battery_health_percent REAL,
            cycle_count INTEGER, payload_json TEXT
        );
        """)
        try db.execute("""
        CREATE TABLE hang_data_file (
            id INTEGER PRIMARY KEY, file_name TEXT UNIQUE, has_hang_tracer_data INTEGER, record_count INTEGER,
            grouped_payload TEXT, payload TEXT, updated_at TEXT
        );
        """)
        try db.execute("""
        CREATE TABLE hang_data (
            id INTEGER PRIMARY KEY, bundle_id TEXT, app_name TEXT, hang_type TEXT, thermal_pressure_level TEXT,
            bucketed_duration TEXT, timestamp TEXT, analysis_date INTEGER
        );
        """)
        try db.execute("""
        CREATE TABLE health_history (
            id INTEGER PRIMARY KEY, file_name TEXT, health_percentage REAL, cycle_count INTEGER, analysis_date TEXT
        );
        """)
        try db.execute("""
        CREATE TABLE charge_power_session (
            id INTEGER PRIMARY KEY, session_id TEXT UNIQUE, device_id TEXT, model_identifier TEXT, model_name TEXT,
            max_wired_w REAL, start_time TEXT, end_time TEXT, is_completed INTEGER
        );
        """)
        try db.execute("""
        CREATE TABLE charge_power_sample (
            id INTEGER PRIMARY KEY, session_id TEXT, timestamp TEXT, battery_level REAL, raw_w REAL,
            adjusted_w REAL, smoothed_w REAL, avg5min_w REAL, confidence REAL
        );
        """)
        try db.execute("""
        CREATE TABLE charge_power_history (
            id INTEGER PRIMARY KEY, history_id TEXT UNIQUE, start_time TEXT, end_time TEXT, duration_seconds REAL,
            peak_power_w REAL, segment_payload TEXT, created_at TEXT, start_level REAL, end_level REAL
        );
        """)
        try db.execute("""
        CREATE TABLE battery_manual_reset_state (
            singleton_id INTEGER PRIMARY KEY, reset_at REAL, overview_model_name TEXT,
            overview_start_date REAL, overview_end_date REAL, overview_file_count INTEGER,
            overview_start_health REAL, overview_end_health REAL, overview_percentile REAL,
            overview_ranked_at REAL
        );
        """)
        try db.execute("""
        CREATE TABLE file_colors (
            id INTEGER PRIMARY KEY, file_name TEXT UNIQUE, hue REAL, saturation REAL, brightness REAL
        );
        """)
    }

    private static func batteryExtraJSON(
        appleRawMax: Int,
        ncc: Int,
        minFCC: Int,
        maxFCC: Int,
        qmaxCell0: Int,
        minimumTemperature: Int,
        maximumTemperature: Int,
        averageTemperature: Int,
        maxDischarge: Int,
        dofu: Int,
        updateTime: Int
    ) -> String {
        let payload: [String: Any] = [
            "last_value_AppleRawMaxCapacity": appleRawMax,
            "last_value_NominalChargeCapacity": ncc,
            "last_value_NCCMin": 3701,
            "last_value_MaximumFCC": maxFCC,
            "last_value_MinimumFCC": minFCC,
            "last_value_QmaxCell0": qmaxCell0,
            "last_value_MaximumQmax": qmaxCell0 + 1,
            "last_value_MinimumQmax": qmaxCell0 - 57,
            "last_value_MinimumTemperature": minimumTemperature,
            "last_value_MaximumTemperature": maximumTemperature,
            "last_value_AverageTemperature": averageTemperature,
            "last_value_MaximumPackVoltage": 4496,
            "last_value_MinimumPackVoltage": 3219,
            "last_value_MaximumChargeCurrent": 6090,
            "last_value_MaximumDischargeCurrent": maxDischarge,
            "last_value_DailyMaxSoc": 82,
            "last_value_DailyMinSoc": 48,
            "last_value_CycleCount": 189,
            "last_value_TotalOperatingTime": 3094,
            "last_value_BatteryHealthMetric": 88,
            "last_value_DOFU": dofu,
            "last_value_UpdateTime": updateTime,
            "derived_value_DecayStabilityGrade": 0,
            "derived_value_CellConsistencyGrade": 2,
            "derived_value_FCCFluctuationAmplitude": maxFCC - minFCC,
            "derived_value_QmaxDispersion": 58
        ]
        let data = try! JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        return String(data: data, encoding: .utf8)!
    }

    private static func insertRows(_ db: SQLiteDatabase, includeUnknownColumn: Bool) throws {
        if includeUnknownColumn {
            try db.execute("ALTER TABLE battery_data ADD COLUMN future_metric REAL;")
        }

        let iphoneRows: [(file: String, date: String, ncc: Double, cycle: Int, avgTemp: Double, maxTemp: Double, health: Double, minFCC: Int, maxFCC: Int, minTenths: Int, rawMax: Int)] = [
            // file, analysisDate, ncc, cycle, avgTemp, maxTemp, health, minFCC, maxFCC, minTenths, rawMax
            ("Analytics-2026-12-30-080012.ips.ca.synced", "1798560000.0", 3736, 189, 30.0, 50.1, 101.19176598049837, 1514, 3793, 51, 3782),
            ("Analytics-2026-12-26-080012.ips.ca.synced", "1798214400.0", 3737, 184, 29.0, 48.7, 101.2188, 1514, 3793, 51, 3764),
            ("Analytics-2026-12-15-080012.ips.ca.synced", "1797264000.0", 3726, 165, 28.0, 45.2, 100.92, 3059, 3793, 123, 3780)
        ]

        for row in iphoneRows {
            let extra = batteryExtraJSON(
                appleRawMax: row.10,
                ncc: Int(row.2),
                minFCC: row.7,
                maxFCC: row.8,
                qmaxCell0: 3862,
                minimumTemperature: row.9,
                maximumTemperature: Int(row.5 * 10),
                averageTemperature: Int(row.4),
                maxDischarge: -6661,
                dofu: 1787184000,
                updateTime: 1798569487
            )
            let sql = """
            INSERT INTO battery_data (file_name, nominal_charge_capacity, ncc_min, average_temperature, cycle_count,
                total_operating_time, system_version, analysis_date, maximum_temperature, is_authentic_accessory,
                file_url, file_md5, hardware_identifier, device_model_name, device_id, source_device_key,
                maximum_capacity_percent, original_battery_status, battery_serial_changed, battery_service_flags,
                service_option, daily_min_soc, raw_line, batteryxxdata, health_percentage, battery_reset_pending,
                product_sku_suffix, product_market, resolved_design_capacity, capacity_profile_version,
                capacity_profile_source, model_identity_source, has_endurance_analysis\(includeUnknownColumn ? ", future_metric" : ""))
            VALUES (\(sqlString(row.0)), \(row.2), 3701.0, \(row.4), \(row.3), 3094.0,
                'iPhone OS 27.2.1 (24B156)', \(sqlString(row.1)), \(row.5), NULL, NULL,
                '4364a489e5e8a8d3c4b1f2a7d9e6c5b4a3f2e1d0c9b8a7f6e5d4c3b2a1f0e9d8',
                'iPhone18,3', 'iPhone 17', '7C9E6679-7425-40DE-944B-E07FC1F90AE7', NULL, 102.0, 0, 0, 4, 0,
                48.0, '{"message":"fixture"}', \(sqlString(extra)), \(row.6), 0, 'CH/A', 'mainland_china',
                3692.0, '2026-11-10', 'cached_model_fallback', 'runtimeFallback', 1\(includeUnknownColumn ? ", 42.0" : ""))
            """
            try db.execute(sql)
        }

        let watchExtra = batteryExtraJSON(
            appleRawMax: 273, ncc: 275, minFCC: 0, maxFCC: 0, qmaxCell0: 297,
            minimumTemperature: 49, maximumTemperature: 446, averageTemperature: 27,
            maxDischarge: 667, dofu: 100, updateTime: 1797871517
        )
        try db.execute("""
        INSERT INTO watch_battery_data (file_name, file_url, file_md5, analysis_date, nominal_charge_capacity,
            ncc_min, average_temperature, cycle_count, total_operating_time, system_version, maximum_temperature,
            hardware_identifier, device_model_name, device_id, maximum_capacity_percent, original_battery_status,
            battery_serial_changed, battery_service_flags, service_option, daily_min_soc, raw_line, batteryxxdata,
            health_percentage)
        VALUES ('Analytics-2026-12-23-000754.0003.ips.ca.synced', NULL,
            'a1b2c3d4e5f60718293a4b5c6d7e8f90a1b2c3d4e5f60718293a4b5c6d7e8f90',
            '1797955200.0', 275.0, 269.0, 27.0, 468, 21725.0, 'Watch OS 26.6 (23U67)', 44.6,
            'iPhone18,3', 'iPhone 17', 'AE1F3C9B-1111-4C2D-9F0A-8E7D6C5B4A39', 96.0, 0, 0, 3, 0, 38.0,
            '{"message":"watch"}', \(sqlString(watchExtra)), 96.5);
        """)
        try db.execute("""
        INSERT INTO watch_battery_data (file_name, file_url, file_md5, analysis_date, nominal_charge_capacity,
            ncc_min, average_temperature, cycle_count, total_operating_time, system_version, maximum_temperature,
            hardware_identifier, device_model_name, device_id, maximum_capacity_percent, original_battery_status,
            battery_serial_changed, battery_service_flags, service_option, daily_min_soc, raw_line, batteryxxdata,
            health_percentage)
        VALUES ('Analytics-2026-12-20-000754.0003.ips.ca.synced', NULL,
            'b2c3d4e5f60718293a4b5c6d7e8f90a1b2c3d4e5f60718293a4b5c6d7e8f90a1',
            '1797696000.0', 276.0, 270.0, 26.5, 466, 21600.0, 'Watch OS 26.6 (23U67)', 44.1,
            'iPhone18,3', 'iPhone 17', 'AE1F3C9B-1111-4C2D-9F0A-8E7D6C5B4A39', 96.0, 0, 0, 3, 0, 41.0,
            '{"message":"watch"}', \(sqlString(watchExtra)), 96.8);
        """)

        let reasonItems = """
        [{"delta": -6, "title": "亮屏耗电偏高", "detail": "亮屏未充 6.45 小时，功耗指数高于近 30 天均值"},
         {"delta": 3, "title": "深度待机表现良好", "detail": "深度待机占比 48%"}]
        """
        for index in 0..<2 {
            let fileName = index == 0 ? "Analytics-2026-12-30-080012.ips.ca.synced" : "Analytics-2026-12-29-080012.ips.ca.synced"
            try db.execute("""
            INSERT INTO endurance_analysis (file_name, analysis_date, created_at, updated_at, score, grade,
                brief_description, reason_summary, reason_items_json, is_score_available,
                screen_on_unplugged_hours, screen_on_charging_hours, total_screen_on_hours, screen_on_display_text,
                total_duration_hours, standby_unplugged_hours, background_unplugged_hours,
                deep_standby_unplugged_hours, screen_off_charging_hours, plugged_idle_hours, charging_hours_total,
                screen_on_unplugged_power_index, standby_power_index, background_power_index,
                deep_standby_power_index, screen_off_charging_power_index, screen_on_charging_power_index,
                plugged_idle_power_index, wifi_primary_seconds, cellular_primary_seconds, unknown_primary_seconds,
                has_primary_network_metrics, bluetooth_connected_hours, has_bluetooth_metrics, low_power_on_hours,
                low_power_toggle_count, optimized_charging_enabled, optimized_charging_engaged_count,
                optimized_charging_idle_hours, smart_charging_enabled, smart_charging_engaged_count,
                smart_charging_charge_limited, wireless_screen_on_seconds, wireless_screen_off_seconds,
                wireless_total_seconds, has_wireless_usage_metrics, unplugged_total_duration_seconds,
                unplugged_count, has_unplugged_metrics, top_category1, top_category2, top_category3,
                high_engagement_category1, high_engagement_category2, total_charge_in_energy,
                total_discharge_energy, background_wake_event_count, screen_on_state_change_count,
                slow_charging_reason_code, has_slow_charging, source_kind)
            VALUES (\(sqlString(fileName)), '2026-12-30T00:42:35Z', '2026-12-30T00:42:35Z',
                '2026-12-30T00:42:35.106Z', 78, 'B', '整体续航表现中等', '亮屏耗电高于均值',
                \(sqlString(reasonItems)), 1, 6.450167970000001, 1.2, 7.65, '7 小时 39 分', 24.0, 9.1, 2.4, 11.5,
                0.8, 2.0, 3.2, 1.12, 0.42, 0.51, 0.18, 0.66, 1.31, 0.24, 43200.0, 28800.0, 0.0, 1, 3.4, 1, 1.1,
                2, 1, 1, 0.7, 1, 0, 0, 600.0, 1200.0, 1800.0, 1, 61200.0, 3, 1, '社交', '视频', '办公', '游戏',
                '摄影', 12.5, 11.8, 340, 88, 3, 1, 'legacy');
            """)
        }

        try db.execute("""
        INSERT INTO bt_xuhang (file_name, analysis_date, screen_on_unplugged_hours, payload, source_kind, updated_at)
        VALUES ('Analytics-2026-12-30-080012.ips.ca.synced', '2026-12-30T00:42:35.106Z', 6.450167970000001,
            '{"screenOnChargingHours":1.2,"screenOnUnpluggedPowerIndex":1.12,"summaryNotes":"高耗电：视频","totalDurationHours":24.0}',
            'legacy', '2026-12-30T00:42:35.106Z');
        """)
        try db.execute("""
        INSERT INTO bt_xuhang (file_name, analysis_date, screen_on_unplugged_hours, payload, source_kind, updated_at)
        VALUES ('Analytics-2026-12-29-080012.ips.ca.synced', '2026-12-29T00:42:35.106Z', 5.9,
            '{"screenOnChargingHours":0.9,"screenOnUnpluggedPowerIndex":1.05,"summaryNotes":"均衡","totalDurationHours":24.0}',
            'legacy', '2026-12-29T00:42:35.106Z');
        """)

        let watchPayload = watchPayloadJSON()
        try db.execute("""
        INSERT INTO watch_endurance_analysis (file_name, analysis_date, created_at, updated_at, os_version,
            unplugged_duration_seconds, screen_on_seconds, screen_on_count, wrist_active_seconds,
            background_wake_seconds, deep_standby_seconds, magnetic_charging_seconds, bluetooth_connected_seconds,
            battery_health_percent, cycle_count, payload_json)
        VALUES ('Analytics-2026-12-23-000754.0003.ips.ca.synced', '2026-12-23T10:21:09Z',
            '2026-12-23T10:21:09Z', '2026-12-23T10:21:09Z', 'Watch OS 26.6 (23U67)', 79200.0, 5400.0, 42,
            7200.0, 3600.0, 18000.0, 3600.0, 14400.0, 96.5, 468, \(sqlString(watchPayload)));
        """)

        try db.execute("""
        INSERT INTO watch_endurance_analysis (file_name, analysis_date, created_at, updated_at, os_version,
            unplugged_duration_seconds, screen_on_seconds, screen_on_count, wrist_active_seconds,
            background_wake_seconds, deep_standby_seconds, magnetic_charging_seconds, bluetooth_connected_seconds,
            battery_health_percent, cycle_count, payload_json)
        VALUES ('Analytics-2026-12-20-000754.0003.ips.ca.synced', '2026-12-20T10:21:09Z',
            '2026-12-20T10:21:09Z', '2026-12-20T10:21:09Z', 'Watch OS 26.6 (23U67)', 78000.0, 5200.0, 40,
            7100.0, 3500.0, 17600.0, 3500.0, 14000.0, 96.8, 466, \(sqlString(watchPayload)));
        """)
        try db.execute("""
        INSERT INTO hang_data_file (file_name, has_hang_tracer_data, record_count, grouped_payload, payload, updated_at)
        VALUES ('Analytics-2026-12-30-080012.ips.ca.synced', 0, 0, '[]', '[]', '2026-12-30T00:42:29.555Z');
        """)
        try db.execute("""
        INSERT INTO hang_data_file (file_name, has_hang_tracer_data, record_count, grouped_payload, payload, updated_at)
        VALUES ('Analytics-2026-12-23-000754.0003.ips.ca.synced', 0, 0, '[]', '[]', '2026-12-23T10:21:05.555Z');
        """)

        try db.execute("""
        INSERT INTO hang_data (bundle_id, app_name, hang_type, thermal_pressure_level, bucketed_duration,
            timestamp, analysis_date)
        VALUES ('com.example.app', '示例应用', 'main_thread_stall', 'nominal', '1-2s',
            '2026-12-30T01:00:00Z', 1798560000);
        """)

        try db.execute("""
        INSERT INTO health_history (file_name, health_percentage, cycle_count, analysis_date)
        VALUES ('Analytics-2026-12-30-080012.ips.ca.synced', 101.19, 189, '1798560000.0');
        """)

        try db.execute("""
        INSERT INTO charge_power_session (session_id, device_id, model_identifier, model_name, max_wired_w,
            start_time, end_time, is_completed)
        VALUES ('session-1', 'device-1', 'iPhone18,3', 'iPhone 17', 27.0,
            '2026-12-30T01:00:00Z', '2026-12-30T02:00:00Z', 1);
        """)
        try db.execute("""
        INSERT INTO charge_power_sample (session_id, timestamp, battery_level, raw_w, adjusted_w, smoothed_w,
            avg5min_w, confidence)
        VALUES ('session-1', '2026-12-30T01:05:00Z', 20, 24.5, 23.9, 24.1, 23.5, 0.92);
        """)
        try db.execute("""
        INSERT INTO charge_power_sample (session_id, timestamp, battery_level, raw_w, adjusted_w, smoothed_w,
            avg5min_w, confidence)
        VALUES ('session-1', '2026-12-30T01:15:00Z', 28, 26.5, 26.0, 26.2, 25.4, 0.95);
        """)
        try db.execute("""
        INSERT INTO charge_power_history (history_id, start_time, end_time, duration_seconds, peak_power_w,
            segment_payload, created_at, start_level, end_level)
        VALUES ('history-1', '2026-12-30T01:00:00Z', '2026-12-30T02:00:00Z', 3600, 27.0, '{"segments":[]}',
            '2026-12-30T02:01:00Z', 20, 80);
        """)

        try db.execute("""
        INSERT INTO battery_manual_reset_state (singleton_id, reset_at, overview_model_name,
            overview_start_date, overview_end_date, overview_file_count, overview_start_health,
            overview_end_health, overview_percentile, overview_ranked_at)
        VALUES (1, 1798560000.0, 'iPhone 17', 1797264000.0, 1798560000.0, 124, 100.92, 101.19, 87.5, 1798560000.0);
        """)

        try db.execute("""
        INSERT INTO file_colors (file_name, hue, saturation, brightness)
        VALUES ('Analytics-2026-12-26-080012.ips.ca.synced', 0.55, 0.8, 0.9);
        """)
    }

    private static func watchPayloadJSON() -> String {
        var segments: [[String: Any]] = []
        for index in 0..<96 {
            var segment: [String: Any] = [:]
            segment["id"] = "seg-\(index)"
            segment["index"] = index
            segment["timeLabel"] = String(format: "%02d:%02d", index / 4, (index % 4) * 15)
            segment["screenOnSeconds"] = index % 7 == 0 ? 120 : 30
            segment["wakeSeconds"] = index % 5 == 0 ? 60 : 15
            segment["audioSeconds"] = 0
            segment["totalActiveSeconds"] = index % 7 == 0 ? 180 : 45
            segments.append(segment)
        }
        var chargingSegments: [[String: Any]] = []
        for index in 0..<96 {
            var segment: [String: Any] = [:]
            segment["id"] = "charge-\(index)"
            segment["index"] = index
            segment["startTimeLabel"] = String(format: "%02d:%02d", index / 4, (index % 4) * 15)
            segment["endTimeLabel"] = "—"
            segment["batteryLevel"] = min(100, 40 + index / 2)
            segment["isCharging"] = index >= 80 ? 1 : 0
            segment["isConnected"] = 1
            chargingSegments.append(segment)
        }
        let payload: [String: Any] = [
            "activeDurations": [
                "recordedSegmentCount": 96,
                "totalActiveSeconds": 5400,
                "totalScreenOnSeconds": 5400,
                "totalWakeSeconds": 1200,
                "segments": segments,
                "topSegments": []
            ],
            "charging": [
                "totalChargingSeconds": 3600,
                "segments": chargingSegments,
                "sessions": [["id": "s1", "startTimeLabel": "20:00", "endTimeLabel": "21:00",
                              "startBatteryLevel": 40, "endBatteryLevel": 80, "segmentCount": 4]]
            ],
            "inductiveCharging": [
                "averageRectifierCurrentMA": 420.5,
                "averageRectifierVoltageV": 5.12,
                "estimatedRectifierPowerW": 2.15,
                "sampleCount": 360
            ],
            "rawHistogram": [
                "backgroundWakeCount": 12,
                "backgroundWakeSeconds": 3600,
                "chargingSeconds": 3600,
                "deepStandbySeconds": 18000,
                "enduranceDurationSeconds": 79200,
                "lowPowerSeconds": 600,
                "lowPowerToggleCount": 2,
                "screenOnStateChangeCount": 88,
                "screenOnUnpluggedSeconds": 5400
            ],
            "batteryConfig": [
                "appleRawMaxCapacity": 273, "batteryHealthMetric": 1106, "cycleCount": 468,
                "maximumCapacityPercent": 96.0, "nominalChargeCapacity": 275
            ],
            "connectivity": ["bluetoothConnectedSeconds": 14400],
            "unpluggedEnergy": ["totalDurationSeconds": 79200, "unpluggedCount": 3],
            "sourceNames": ["Powerlog", "BatteryConfigValueHistogramFinal_V2"]
        ]
        let data = try! JSONSerialization.data(withJSONObject: payload, options: [])
        return String(data: data, encoding: .utf8)!
    }

    // MARK: - .ips 夹具

    static func makeAnalyticsIPS(in directory: URL, fileName: String = "Analytics-2026-12-30-080012.ips.ca.synced") throws -> URL {
        let header: [String: Any] = [
            "bug_type": "211",
            "os_version": "iPhone OS 27.2.1 (24B156)",
            "timestamp": "2026-12-30 08:00:12.00 +0800",
            "name": "Analytics",
            "incident_id": "FIXTURE-INCIDENT"
        ]
        let firstEvent: [String: Any] = [
            "name": "BatteryConfigValueHistogramFinal_V2",
            "uuid": "UUID-1",
            "message": [
                "last_value_NominalChargeCapacity": 3730,
                "last_value_CycleCount": 180,
                "last_value_MinimumFCC": 3059,
                "last_value_MaximumFCC": 3793,
                "last_value_UpdateTime": 1798500000,
                "last_value_MinimumTemperature": 123,
                "last_value_MaximumTemperature": 452,
                "last_value_AverageTemperature": 28,
                "last_value_MaximumDischargeCurrent": -6661,
                "last_value_AppleRawMaxCapacity": 3780,
                "last_value_QmaxCell0": 3862,
                "last_value_MaximumQmax": 3863,
                "last_value_MinimumQmax": 3805,
                "last_value_MaximumPackVoltage": 4496,
                "last_value_MinimumPackVoltage": 3219,
                "last_value_MaximumChargeCurrent": 6090,
                "last_value_DailyMaxSoc": 82,
                "last_value_DailyMinSoc": 48,
                "last_value_TotalOperatingTime": 3094,
                "last_value_BatteryHealthMetric": 88,
                "last_value_DOFU": 1787184000,
                "last_value_batteryServiceFlags": 4,
                "last_value_ServiceOption": 0,
                "last_value_BatterySerialChanged": 0,
                "last_value_MaximumCapacityPercent": 102,
                "derived_value_DecayStabilityGrade": 0,
                "derived_value_CellConsistencyGrade": 2,
                "derived_value_FCCFluctuationAmplitude": 2279,
                "derived_value_QmaxDispersion": 58
            ]
        ]
        let secondEvent: [String: Any] = [
            "name": "BatteryConfigValueHistogramFinal_V2",
            "uuid": "UUID-2",
            "message": [
                "last_value_NominalChargeCapacity": 3736,
                "last_value_CycleCount": 189,
                "last_value_MinimumFCC": 1514,
                "last_value_MaximumFCC": 3793,
                "last_value_UpdateTime": 1798569487,
                "last_value_MinimumTemperature": 51,
                "last_value_MaximumTemperature": 501,
                "last_value_AverageTemperature": 30,
                "last_value_MaximumDischargeCurrent": -6661,
                "last_value_AppleRawMaxCapacity": 3782,
                "last_value_QmaxCell0": 3862,
                "last_value_MaximumQmax": 3863,
                "last_value_MinimumQmax": 3805,
                "derived_value_DecayStabilityGrade": 0,
                "derived_value_CellConsistencyGrade": 2,
                "derived_value_FCCFluctuationAmplitude": 2279,
                "derived_value_QmaxDispersion": 58
            ]
        ]
        let unpluggedEvent: [String: Any] = [
            "name": "UnpluggedDurationEnergyViewNew",
            "uuid": "UUID-3",
            "message": [
                "unpluggedDurationSeconds": 61200,
                "unpluggedCount": 3,
                "chargeEnergy": 38.5,
                "dischargeEnergy": 36.2
            ]
        ]
        let supplementary: [String: Any] = [
            "name": "BatteryTimeAtHighSocLast",
            "uuid": "UUID-4",
            "message": ["highSocSeconds": 7200]
        ]

        var lines: [String] = []
        for object in [header, firstEvent, secondEvent, unpluggedEvent, supplementary] {
            let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
            lines.append(String(data: data, encoding: .utf8)!)
        }
        lines.append(String(repeating: " ", count: 0))
        let content = lines.joined(separator: "\n") + "\n"
        let url = directory.appendingPathComponent(fileName)
        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    static func makeSessionIPS(in directory: URL, fileName: String = "Analytics-2026-12-30-000754-session.ips.ca.synced") throws -> URL {
        let header: [String: Any] = [
            "bug_type": "211",
            "os_version": "iPhone OS 27.2.1 (24B156)",
            "timestamp": "2026-12-30 00:07:54.00 +0800",
            "name": "Analytics"
        ]
        let data = try JSONSerialization.data(withJSONObject: header, options: [.sortedKeys])
        let content = String(data: data, encoding: .utf8)! + "\n{\"name\":\"SessionEnded\"}\n{\"name\":\"SessionStarted\"}\n{\"name\":\"SessionInfo\"}\n"
        let url = directory.appendingPathComponent(fileName)
        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// 复刻文档 7.2 的 2026-12-14 ～ 12-30 序列。
    static func dailyStabilitySeries() -> [StabilityPoint] {
        let rows: [(day: Int, cycle: Int, ncc: Double, rawMax: Double, qmax: Double, minT: Double, minFCC: Int)] = [
            (14, 163, 3725, 3782, 3862, 16.8, 3404),
            (15, 165, 3726, 3780, 3862, 12.3, 3059),
            (16, 166, 3730, 3781, 3862, 12.3, 3059),
            (17, 167, 3729, 3779, 3862, 12.3, 3059),
            (18, 168, 3731, 3780, 3862, 12.3, 3059),
            (19, 169, 3732, 3781, 3862, 12.3, 3059),
            (20, 170, 3733, 3780, 3862, 12.3, 3059),
            (21, 171, 3734, 3780, 3862, 12.3, 3059),
            (22, 172, 3735, 3781, 3862, 12.3, 3059),
            (23, 173, 3735, 3781, 3862, 12.3, 3059),
            (24, 180, 3738, 3781, 3862, 12.3, 3059),
            (25, 182, 3738, 3780, 3862, 12.3, 3059),
            (26, 184, 3737, 3764, 3862, 5.1, 1514),
            (27, 185, 3737, 3770, 3862, 5.1, 1514),
            (28, 187, 3736, 3778, 3862, 5.1, 1514),
            (29, 188, 3736, 3780, 3862, 5.1, 1514),
            (30, 189, 3736, 3782, 3862, 5.1, 1514)
        ]
        return rows.map { row in
            StabilityPoint(
                date: date(2026, 12, row.day),
                minimumFCC: row.minFCC,
                maximumFCC: 3793,
                nominalChargeCapacity: row.ncc,
                appleRawMaxCapacity: row.rawMax,
                qmaxCell0: row.qmax,
                minimumTemperatureC: row.minT,
                healthPercentage: row.ncc / 3692.0 * 100.0,
                cycleCount: row.cycle
            )
        }
    }
}
