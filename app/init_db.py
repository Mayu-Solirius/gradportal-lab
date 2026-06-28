import sqlite3
import os

DB_PATH = "/app/database.db"

conn = sqlite3.connect(DB_PATH)
cursor = conn.cursor()

cursor.execute("""
CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    username TEXT NOT NULL,
    password TEXT NOT NULL,
    role TEXT NOT NULL
)
""")

cursor.execute("DELETE FROM users")
cursor.execute("INSERT INTO users (username, password, role) VALUES ('admin', 'admin123', 'admin')")

conn.commit()
conn.close()
print("Database initialised.")
