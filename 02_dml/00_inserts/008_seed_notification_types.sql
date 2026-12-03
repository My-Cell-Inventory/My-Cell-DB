INSERT INTO audit.notification_types (code, name, icon, tone) VALUES
    ('sale_below_cost', 'Sale below cost', 'trending-down', 'warning'),
    ('cash_discrepancy', 'Cash discrepancy', 'wallet', 'warning'),
    ('exchange_approved', 'Exchange approved', 'repeat', 'info'),
    ('warranty_registered', 'Warranty registered', 'shield', 'info'),
    ('damaged_product', 'Damaged product', 'package-x', 'warning'),
    ('low_stock', 'Low stock', 'package', 'warning'),
    ('physical_inventory_due', 'Physical inventory due', 'calendar', 'info');
