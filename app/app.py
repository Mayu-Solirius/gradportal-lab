import os
import sqlite3
from flask import Flask, request, session, redirect, url_for, render_template, send_file, Response

app = Flask(__name__)
app.secret_key = "dev-secret-key"

DB_PATH = "/app/database.db"
PAGES_DIR = "/app/pages"


def get_db():
    return sqlite3.connect(DB_PATH)


# ---------------------------------------------------------------------------
# Routes
# ---------------------------------------------------------------------------

@app.route("/")
def index():
    return render_template("index.html")


@app.route("/robots.txt")
def robots():
    content = (
        "User-agent: *\n"
        "Disallow: /admin_login\n"
        "Disallow: /dev_notes\n"
        "Disallow: /backup.zip\n"
    )
    return Response(content, mimetype="text/plain")


@app.route("/admin_login", methods=["GET", "POST"])
def admin_login():
    error = None
    if request.method == "POST":
        username = request.form.get("username", "")
        password = request.form.get("password", "")
        try:
            conn = get_db()
            cursor = conn.cursor()
            # Deliberately vulnerable: string interpolation, no parameterisation
            query = f"SELECT * FROM users WHERE username = '{username}' AND password = '{password}'"
            cursor.execute(query)
            user = cursor.fetchone()
            conn.close()
        except Exception:
            user = None
        if user:
            session["admin"] = True
            return redirect(url_for("admin"))
        else:
            error = "Invalid credentials."
    return render_template("admin_login.html", error=error)


@app.route("/admin")
def admin():
    if not session.get("admin"):
        return redirect(url_for("admin_login"))
    return render_template("admin.html")


@app.route("/admin/diagnostics", methods=["GET", "POST"])
def diagnostics():
    if not session.get("admin"):
        return redirect(url_for("admin_login"))
    output = None
    if request.method == "POST":
        host = request.form.get("host", "")
        # Deliberately vulnerable: unsanitised shell command
        output = os.popen(f"ping -c 1 {host}").read()
    return render_template("diagnostics.html", output=output)


@app.route("/dev_notes")
def dev_notes():
    return render_template("dev_notes.html")


@app.route("/backup.zip")
def backup():
    path = "/app/static/backup.zip"
    return send_file(path, as_attachment=True)


@app.route("/view")
def view():
    filename = request.args.get("file", "welcome.txt")
    # Deliberately vulnerable: no sanitisation of path traversal sequences
    filepath = os.path.join(PAGES_DIR, filename)
    try:
        with open(filepath, "r") as f:
            content = f.read()
    except FileNotFoundError:
        content = "File not found."
    except PermissionError:
        content = "Permission denied."
    except Exception as e:
        content = f"Error: {e}"
    return render_template("view.html", filename=filename, content=content)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=80)
