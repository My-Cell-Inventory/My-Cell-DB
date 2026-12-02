INSERT INTO identity.modules (code, name, created_by) VALUES
    ('RF-1', 'Identity and access', 'system'),
    ('RF-2', 'Stores and sellers', 'system'),
    ('RF-3', 'Products and pricing', 'system'),
    ('RF-4', 'Inventory and stock receipts', 'system'),
    ('RF-5', 'Sales and cash', 'system'),
    ('RF-6', 'Exchanges and warranties', 'system'),
    ('RF-7', 'Stock control', 'system'),
    ('RF-8', 'Reporting', 'system'),
    ('RF-9', 'Notifications and audit', 'system');

INSERT INTO identity.roles (name, created_by) VALUES ('owner', 'system'), ('manager', 'system');

INSERT INTO identity.permissions (code, description, module_id, created_by)
SELECT seed.code, seed.description, m.module_id, 'system'
FROM (VALUES
    ('RF-1', 'identity.manage_users', 'Manage user accounts'),
    ('RF-1', 'identity.delegate_modules', 'Delegate modules to secondary owners'),
    ('RF-2', 'stores.manage', 'Manage stores and sellers'),
    ('RF-2', 'stores.list_active_sellers', 'List active sellers on an assigned store'),
    ('RF-3', 'catalog.manage', 'Manage products, categories and pricing'),
    ('RF-3', 'catalog.view_sale_prices', 'View products with sale prices'),
    ('RF-4', 'inventory.receive_stock', 'Register manual and CSV stock receipts'),
    ('RF-4', 'inventory.view', 'View stock and inventory movements'),
    ('RF-4', 'inventory.void_receipts', 'Void stock receipts'),
    ('RF-5', 'sales.register', 'Register a sale'),
    ('RF-5', 'sales.view_daily', 'View daily sales'),
    ('RF-5', 'sales.lookup_receipt', 'Look up the limited receipt view'),
    ('RF-5', 'sales.record_withdrawal', 'Record cash withdrawals'),
    ('RF-5', 'sales.close_cash', 'Close the daily cash register'),
    ('RF-5', 'sales.view_history', 'View sales and cash history'),
    ('RF-5', 'sales.void', 'Void sales'),
    ('RF-6', 'after_sales.register', 'Register exchanges and warranties'),
    ('RF-6', 'after_sales.view_history', 'View exchanges and warranties by store and date'),
    ('RF-7', 'stock_control.record_damage', 'Record damaged stock'),
    ('RF-7', 'stock_control.view_damage', 'View damaged stock'),
    ('RF-7', 'stock_control.manage_counts', 'Manage physical counts'),
    ('RF-7', 'stock_control.view_count_results', 'View physical count results'),
    ('RF-8', 'reporting.view', 'View management reports'),
    ('RF-8', 'reporting.view_daily', 'View daily sales and cash reports'),
    ('RF-8', 'reporting.export', 'Export management reports'),
    ('RF-9', 'audit.view_notifications', 'View and mark notifications as read'),
    ('RF-9', 'audit.configure_email', 'Configure email settings'),
    ('RF-9', 'audit.view_log', 'View the audit log')
) AS seed(module_code, code, description)
JOIN identity.modules AS m ON m.code = seed.module_code;

INSERT INTO identity.role_permissions (role_id, permission_id, created_by)
SELECT r.role_id, p.permission_id, 'system'
FROM identity.roles AS r CROSS JOIN identity.permissions AS p
WHERE r.name = 'owner'
   OR (r.name = 'manager' AND p.code IN (
       'stores.list_active_sellers',
       'catalog.view_sale_prices',
       'sales.register',
       'sales.view_daily',
       'sales.lookup_receipt',
       'sales.record_withdrawal',
       'sales.close_cash',
       'after_sales.register',
       'stock_control.record_damage',
       'stock_control.view_damage',
       'stock_control.view_count_results',
       'reporting.view_daily',
       'audit.view_notifications'
   ));
