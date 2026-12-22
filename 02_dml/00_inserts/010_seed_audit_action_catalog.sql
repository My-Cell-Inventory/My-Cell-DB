INSERT INTO audit.action_types (code, description, created_by) VALUES
    ('identity.login', 'Successful user login', 'system'),
    ('identity.logout', 'Successful user logout', 'system'),
    ('identity.store_created', 'Store created', 'system'),
    ('identity.product_created', 'Product created', 'system'),
    ('identity.price_changed', 'Product price changed', 'system'),
    ('identity.stock_receipt_created', 'Stock receipt created', 'system'),
    ('identity.stock_receipt_voided', 'Stock receipt voided', 'system'),
    ('identity.sale_created', 'Sale created', 'system'),
    ('identity.sale_voided', 'Sale voided', 'system'),
    ('identity.cash_closed', 'Cash register closed', 'system'),
    ('identity.after_sales_created', 'After-sales operation created', 'system'),
    ('identity.damage_created', 'Damaged stock recorded', 'system'),
    ('identity.physical_inventory_created', 'Physical inventory created', 'system'),
    ('identity.physical_inventory_closed', 'Physical inventory closed', 'system'),
    ('identity.smtp_updated', 'SMTP configuration updated', 'system')
ON CONFLICT (code) DO UPDATE
SET
    description = EXCLUDED.description,
    updated_by = 'system',
    updated_at = NOW();
