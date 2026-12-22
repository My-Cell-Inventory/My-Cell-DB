DELETE FROM audit.action_types
WHERE code IN (
    'identity.login',
    'identity.logout',
    'identity.store_created',
    'identity.product_created',
    'identity.price_changed',
    'identity.stock_receipt_created',
    'identity.stock_receipt_voided',
    'identity.sale_created',
    'identity.sale_voided',
    'identity.cash_closed',
    'identity.after_sales_created',
    'identity.damage_created',
    'identity.physical_inventory_created',
    'identity.physical_inventory_closed',
    'identity.smtp_updated'
);
