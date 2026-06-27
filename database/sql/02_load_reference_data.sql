-- ============================================================================
-- Reference Data for E-Commerce Database
-- ============================================================================
-- This file contains manufacturers, items, and sample transactions

-- Insert sample manufacturers
INSERT INTO manufacturers (manufacturer_name) VALUES
('Apple Inc.'),
('Samsung Electronics'),
('Sony Corporation'),
('Nike Inc.'),
('Adidas AG'),
('Microsoft Corporation'),
('Dell Technologies'),
('HP Inc.'),
('Logitech International'),
('Canon Inc.');

-- Insert sample items
INSERT INTO items (item_name, manufacturer_id, cost, weight_kg) VALUES
-- Electronics
('iPhone 14 Pro', 1, 999.00, 0.206),
('MacBook Pro 14"', 1, 1999.00, 1.600),
('AirPods Pro', 1, 249.00, 0.056),
('Galaxy S23 Ultra', 2, 1199.00, 0.234),
('Galaxy Watch 5', 2, 279.00, 0.033),
('PlayStation 5', 3, 499.00, 4.500),
('Sony WH-1000XM5 Headphones', 3, 399.00, 0.250),
('Xbox Series X', 6, 499.00, 4.450),
('Surface Laptop 5', 6, 1299.00, 1.290),
('Dell XPS 13', 7, 1399.00, 1.270),

-- Apparel
('Air Max 270', 4, 150.00, 0.600),
('Air Jordan 1', 4, 170.00, 0.650),
('Nike Pro Training Shirt', 4, 35.00, 0.200),
('Ultraboost 22', 5, 180.00, 0.580),
('Stan Smith Shoes', 5, 85.00, 0.500),
('Adidas Track Jacket', 5, 70.00, 0.350),

-- Accessories
('MX Master 3S Mouse', 9, 99.00, 0.141),
('K380 Keyboard', 9, 39.00, 0.423),
('EOS R6 Camera', 10, 2499.00, 0.680),
('HP LaserJet Pro', 8, 299.00, 7.800);
