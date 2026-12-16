ALTER TABLE activity_logs ADD COLUMN previous_scheduled_for TEXT;
ALTER TABLE activity_logs ADD COLUMN new_scheduled_for TEXT
  CHECK ((previous_scheduled_for IS NULL AND new_scheduled_for IS NULL)
    OR (action = 'postponed' AND previous_scheduled_for IS NOT NULL
        AND new_scheduled_for IS NOT NULL AND new_scheduled_for < previous_scheduled_for));
