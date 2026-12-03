DELETE FROM audit.notification_types WHERE code IN ('sale_below_cost', 'cash_discrepancy', 'exchange_approved', 'warranty_registered', 'damaged_product', 'low_stock', 'physical_inventory_due');
