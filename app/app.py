from flask import Flask, render_template, request, redirect, url_for, session, jsonify, Response
import mysql.connector, hashlib, os, csv, io

app = Flask(__name__)
app.secret_key = os.environ.get('SECRET_KEY', 'loanbridge-secret-key-2024')

DB_CONFIG = {
    'host':     os.environ.get('DB_HOST', 'localhost'),
    'user':     os.environ.get('DB_USER', 'lbadmin'),
    'password': os.environ.get('DB_PASS', 'LoanBridge2026'),
    'database': 'loanbridge'
}

def db():
    return mysql.connector.connect(**DB_CONFIG)

@app.route('/')
def index():
    return redirect(url_for('login') if 'user' not in session else url_for('dashboard'))

@app.route('/login', methods=['GET', 'POST'])
def login():
    error = None
    if request.method == 'POST':
        try:
            conn = db()
            cur = conn.cursor(dictionary=True)
            ph = hashlib.sha256(request.form['password'].encode()).hexdigest()
            cur.execute('SELECT * FROM users WHERE username=%s AND password_hash=%s',
                        (request.form['username'], ph))
            user = cur.fetchone()
            if user:
                session['user'] = user['username']
                session['role'] = user['role']
                session['user_id'] = user['id']
                return redirect(url_for('dashboard'))
            error = 'Invalid username or password.'
        except Exception as e:
            error = f'DB error: {e}'
    return render_template('login.html', error=error)

@app.route('/dashboard')
def dashboard():
    if 'user' not in session: return redirect(url_for('login'))
    conn = db(); cur = conn.cursor(dictionary=True)
    cur.execute('SELECT COUNT(*) c FROM loans'); total = cur.fetchone()['c']
    cur.execute("SELECT COUNT(*) c FROM loans WHERE status='pending'"); pend = cur.fetchone()['c']
    cur.execute("SELECT COUNT(*) c FROM loans WHERE status='approved'"); appr = cur.fetchone()['c']
    cur.execute("SELECT COALESCE(SUM(amount),0) s FROM loans WHERE status='disbursed'"); disb = cur.fetchone()['s']
    cur.execute('''SELECT l.id, c.name, l.amount, l.status, l.applied_at
                   FROM loans l JOIN customers c ON l.customer_id=c.id
                   ORDER BY l.applied_at DESC LIMIT 5''')
    recent = cur.fetchall()
    return render_template('dashboard.html', total=total, pending=pend,
                           approved=appr, disbursed=disb, recent=recent,
                           user=session['user'], role=session['role'])

@app.route('/customers')
def customers():
    if 'user' not in session: return redirect(url_for('login'))
    conn = db(); cur = conn.cursor(dictionary=True)
    cur.execute('SELECT * FROM customers ORDER BY name')
    return render_template('customers.html', customers=cur.fetchall(), user=session['user'], role=session['role'])

@app.route('/customers/add', methods=['GET', 'POST'])
def add_customer():
    if 'user' not in session: return redirect(url_for('login'))
    if request.method == 'POST':
        conn = db(); cur = conn.cursor()
        cur.execute('INSERT INTO customers(name,email,phone,address) VALUES(%s,%s,%s,%s)',
            (request.form['name'], request.form['email'],
             request.form['phone'], request.form['address']))
        conn.commit()
        return redirect(url_for('customers'))
    return render_template('add_customer.html', user=session['user'])

@app.route('/loans')
def loans():
    if 'user' not in session: return redirect(url_for('login'))
    conn = db(); cur = conn.cursor(dictionary=True)
    cur.execute('''SELECT l.*, c.name customer_name FROM loans l
                   JOIN customers c ON l.customer_id=c.id ORDER BY l.applied_at DESC''')
    return render_template('loans.html', loans=cur.fetchall(), user=session['user'], role=session['role'])

@app.route('/loans/apply', methods=['GET', 'POST'])
def apply_loan():
    if 'user' not in session: return redirect(url_for('login'))
    conn = db(); cur = conn.cursor(dictionary=True)
    if request.method == 'POST':
        cur.execute('''INSERT INTO loans(customer_id,amount,interest_rate,tenure_months,purpose)
                       VALUES(%s,%s,%s,%s,%s)''',
            (request.form['customer_id'], request.form['amount'],
             request.form['interest_rate'], request.form['tenure_months'],
             request.form['purpose']))
        conn.commit()
        return redirect(url_for('loans'))
    cur.execute('SELECT id, name FROM customers ORDER BY name')
    return render_template('apply_loan.html', customers=cur.fetchall(), user=session['user'])

@app.route('/loans/<int:lid>/update', methods=['POST'])
def update_loan(lid):
    if session.get('role') not in ['admin', 'manager']: return redirect(url_for('loans'))
    conn = db(); cur = conn.cursor()
    cur.execute('UPDATE loans SET status=%s WHERE id=%s', (request.form['status'], lid))
    conn.commit()
    return redirect(url_for('loans'))

@app.route('/customers/<int:cid>/delete', methods=['POST'])
def delete_customer(cid):
    if session.get('role') != 'admin': return redirect(url_for('customers'))
    conn = db(); cur = conn.cursor(dictionary=True)
    cur.execute('SELECT COUNT(*) c FROM loans WHERE customer_id=%s', (cid,))
    count = cur.fetchone()['c']
    if count == 0:
        cur.execute('DELETE FROM customers WHERE id=%s', (cid,))
        conn.commit()
    return redirect(url_for('customers'))

@app.route('/loans/<int:lid>/delete', methods=['POST'])
def delete_loan(lid):
    if session.get('role') != 'admin': return redirect(url_for('loans'))
    conn = db(); cur = conn.cursor()
    cur.execute('DELETE FROM loans WHERE id=%s', (lid,))
    conn.commit()
    return redirect(url_for('loans'))

@app.route('/users')
def users():
    if session.get('role') != 'admin': return redirect(url_for('dashboard'))
    conn = db(); cur = conn.cursor(dictionary=True)
    cur.execute('SELECT id, username, role, created_at FROM users ORDER BY username')
    return render_template('users.html', users=cur.fetchall(), user=session['user'], role=session['role'])

@app.route('/users/add', methods=['GET', 'POST'])
def add_user():
    if session.get('role') != 'admin': return redirect(url_for('dashboard'))
    if request.method == 'POST':
        conn = db(); cur = conn.cursor()
        ph = hashlib.sha256(request.form['password'].encode()).hexdigest()
        cur.execute('INSERT INTO users(username,password_hash,role) VALUES(%s,%s,%s)',
            (request.form['username'], ph, request.form['role']))
        conn.commit()
        return redirect(url_for('users'))
    return render_template('add_user.html', user=session['user'], role=session['role'])

@app.route('/users/<int:uid>/delete', methods=['POST'])
def delete_user(uid):
    if session.get('role') != 'admin': return redirect(url_for('users'))
    if uid == session.get('user_id'): return redirect(url_for('users'))
    conn = db(); cur = conn.cursor()
    cur.execute('DELETE FROM users WHERE id=%s', (uid,))
    conn.commit()
    return redirect(url_for('users'))

@app.route('/logout')
def logout():
    session.clear()
    return redirect(url_for('login'))

@app.route('/reports')
def reports():
    if session.get('role') not in ['admin', 'manager']:
        return redirect(url_for('dashboard'))
    
    conn = db()
    cur = conn.cursor(dictionary=True)
    
    # Filters
    start_date = request.args.get('start_date')
    end_date = request.args.get('end_date')
    status = request.args.get('status')
    customer_id = request.args.get('customer_id')
    export = request.args.get('export')
    
    query = '''SELECT l.id, c.name as customer_name, l.amount, l.interest_rate, l.tenure_months, 
               l.purpose, l.status, l.applied_at 
               FROM loans l JOIN customers c ON l.customer_id = c.id WHERE 1=1'''
    params = []
    
    if start_date:
        query += ' AND DATE(l.applied_at) >= %s'
        params.append(start_date)
    if end_date:
        query += ' AND DATE(l.applied_at) <= %s'
        params.append(end_date)
    if status:
        query += ' AND l.status = %s'
        params.append(status)
    if customer_id:
        query += ' AND l.customer_id = %s'
        params.append(customer_id)
        
    query += ' ORDER BY l.applied_at DESC'
    
    cur.execute(query, tuple(params))
    filtered_loans = cur.fetchall()
    
    if export == 'csv':
        si = io.StringIO()
        cw = csv.writer(si)
        cw.writerow(['ID', 'Customer', 'Amount', 'Interest Rate', 'Tenure', 'Purpose', 'Status', 'Applied At'])
        for l in filtered_loans:
            cw.writerow([l['id'], l['customer_name'], l['amount'], l['interest_rate'], 
                         l['tenure_months'], l['purpose'], l['status'], l['applied_at']])
        return Response(si.getvalue(), mimetype='text/csv', 
                        headers={'Content-Disposition': 'attachment; filename=reports.csv'})

    # Summary metrics
    total_loans = len(filtered_loans)
    total_disbursed = sum(l['amount'] for l in filtered_loans if l['status'] == 'disbursed')
    approved_loans = sum(1 for l in filtered_loans if l['status'] in ['approved', 'disbursed', 'closed'])
    approval_rate = (approved_loans / total_loans * 100) if total_loans > 0 else 0
    avg_loan_size = (sum(l['amount'] for l in filtered_loans) / total_loans) if total_loans > 0 else 0

    # Trend Chart Data (Last 12 months)
    cur.execute('''SELECT DATE_FORMAT(applied_at, '%%Y-%%m') as month,
                   COUNT(*) as applied,
                   SUM(CASE WHEN status IN ('approved', 'disbursed', 'closed') THEN 1 ELSE 0 END) as approved,
                   SUM(CASE WHEN status = 'disbursed' THEN 1 ELSE 0 END) as disbursed
                   FROM loans
                   WHERE applied_at >= DATE_SUB(CURDATE(), INTERVAL 12 MONTH)
                   GROUP BY DATE_FORMAT(applied_at, '%%Y-%%m')
                   ORDER BY month ASC''')
    monthly_trend = cur.fetchall()
    
    months = [row['month'] for row in monthly_trend]
    trend_applied = [row['applied'] for row in monthly_trend]
    trend_approved = [int(row['approved']) for row in monthly_trend]
    trend_disbursed = [int(row['disbursed']) for row in monthly_trend]
    
    # Get all customers for the filter dropdown
    cur.execute('SELECT id, name FROM customers ORDER BY name')
    customers = cur.fetchall()

    return render_template('reports.html', loans=filtered_loans, total_loans=total_loans,
                           total_disbursed=total_disbursed, approval_rate=approval_rate,
                           avg_loan_size=avg_loan_size, customers=customers,
                           months=months, trend_applied=trend_applied,
                           trend_approved=trend_approved, trend_disbursed=trend_disbursed,
                           user=session['user'], role=session['role'])

@app.route('/health')
def health():
    return jsonify({'status': 'healthy', 'service': 'LoanBridge Portal'}), 200

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000, debug=False)
