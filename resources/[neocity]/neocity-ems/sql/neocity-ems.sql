-- ============================================================
-- Neocity EMS - SQL (ESX Legacy)
-- À importer dans ta base (phpMyAdmin / HeidiSQL).
-- INSERT IGNORE : sans danger si le job / les items existent déjà.
-- ============================================================

-- Job ambulance + grades
INSERT IGNORE INTO `jobs` (`name`, `label`, `whitelisted`) VALUES
('ambulance', 'EMS', 1);

INSERT IGNORE INTO `job_grades` (`job_name`, `grade`, `name`, `label`, `salary`, `skin_male`, `skin_female`) VALUES
('ambulance', 0, 'ambulancier', 'Ambulancier',  200, '{}', '{}'),
('ambulance', 1, 'medecin',     'Médecin',      350, '{}', '{}'),
('ambulance', 2, 'chirurgien',  'Chirurgien',   500, '{}', '{}'),
('ambulance', 3, 'chef',        'Médecin-chef', 700, '{}', '{}');

-- Compte société (factures + coffre du chef)
-- Nécessite la ressource esx_addonaccount. Sans elle, les factures
-- vont à 100 % au paramedic et le coffre est désactivé.
INSERT IGNORE INTO `addon_account` (`name`, `label`, `shared`) VALUES
('society_ambulance', 'EMS', 1);

-- Items de la pharmacie
-- (structure ESX Legacy : name, label, weight, rare, can_remove)
INSERT IGNORE INTO `items` (`name`, `label`, `weight`, `rare`, `can_remove`) VALUES
('bandage',       'Bandage',        1, 0, 1),
('medkit',        'Kit médical',    2, 0, 1),
('defibrillator', 'Défibrillateur', 3, 0, 1);
