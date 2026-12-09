-- just for your reference doesn't actually create the tables
-- this is what the local store is defined as
CREATE TABLE workout_sessions (
    session_id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    start_time TEXT NOT NULL,
    end_time TEXT,
    updated_at TEXT NOT NULL,
    deleted_at TEXT
);

CREATE TABLE exercise_log (
    exercise_log_id TEXT PRIMARY KEY,
    session_id TEXT NOT NULL,
    exercise_id TEXT NOT NULL, -- slug
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    deleted_at TEXT,
    is_pending INTEGER NOT NULL DEFAULT 1, 
    FOREIGN KEY (session_id) REFERENCES workout_sessions(session_id) ON DELETE CASCADE
);

CREATE TABLE set_log (
    set_log_id TEXT PRIMARY KEY,
    exercise_log_id TEXT NOT NULL,
    weight REAL NOT NULL DEFAULT 0,
    repetitions INTEGER NOT NULL DEFAULT 0,
    deleted_at TEXT,
    FOREIGN KEY (exercise_log_id) REFERENCES exercise_log(exercise_log_id) ON DELETE CASCADE
);

CREATE TABLE settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
);

CREATE INDEX idx_local_sessions_user ON workout_sessions(user_id);
CREATE INDEX idx_local_logs_session ON exercise_log(session_id);
CREATE INDEX idx_local_logs_pending ON exercise_log(is_pending);