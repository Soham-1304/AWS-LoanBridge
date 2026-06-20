-- LoanBridge Microfinance Cloud — Database Schema
-- Run on the RDS MySQL instance: mysql -h YOUR-RDS-ENDPOINT -u lbadmin -p

USE loanbridge;

CREATE TABLE users (
    id            INT AUTO_INCREMENT PRIMARY KEY,
    username      VARCHAR(50) UNIQUE NOT NULL,
    password_hash VARCHAR(64) NOT NULL,
    role          ENUM('admin','manager','staff') DEFAULT 'staff',
    created_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE customers (
    id         INT AUTO_INCREMENT PRIMARY KEY,
    name       VARCHAR(100) NOT NULL,
    email      VARCHAR(100),
    phone      VARCHAR(15),
    address    TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE loans (
    id             INT AUTO_INCREMENT PRIMARY KEY,
    customer_id    INT NOT NULL,
    amount         DECIMAL(12,2) NOT NULL,
    interest_rate  DECIMAL(5,2) NOT NULL,
    tenure_months  INT NOT NULL,
    purpose        VARCHAR(200),
    status         ENUM('pending','approved','rejected','disbursed','closed') DEFAULT 'pending',
    applied_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (customer_id) REFERENCES customers(id)
);

-- App users (passwords hashed with SHA-256).
-- Change these passwords before using outside a local demo.
INSERT INTO users (username, password_hash, role) VALUES
('admin',    SHA2('Admin@1234', 256),   'admin'),
('manager1', SHA2('Manager@1234', 256), 'manager'),
('staff1',   SHA2('Staff@1234', 256),   'staff');

-- Sample rural microfinance customers
INSERT INTO customers (name, email, phone, address) VALUES
('Ramesh Kumar', 'ramesh@ex.com', '9876543210', 'Village Rampur, UP'),
('Sunita Devi',  NULL,            '9876543211', 'Village Gonda, UP'),
('Mahesh Yadav', NULL,            '9876543212', 'Town Deoria, UP');

-- Sample loan applications
INSERT INTO loans (customer_id, amount, interest_rate, tenure_months, purpose, status) VALUES
(1, 50000, 12.5, 24, 'Agriculture - Tractor', 'approved'),
(2, 30000, 13.0, 18, 'Small Business - Tailoring', 'pending'),
(3, 75000, 12.0, 36, 'Home Improvement', 'disbursed');
