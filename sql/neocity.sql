-- ===========================================================
-- Neocity - SQL complet (ESX Legacy)
-- A importer dans ta base (phpMyAdmin / HeidiSQL), une seule fois.
-- INSERT IGNORE : sans danger si les jobs/items existent deja.
-- ===========================================================

-- Jobs EMS + Police
INSERT IGNORE INTO `jobs` (`name`, `label`, `whitelisted`) VALUES
('ambulance', 'EMS', 1),
('police', 'Police', 1),
('firefighter', 'Pompiers', 1),
('mechanic', 'Mécanicien', 0);

-- Grades EMS (0 a 3)
INSERT IGNORE INTO `job_grades` (`job_name`, `grade`, `name`, `label`, `salary`, `skin_male`, `skin_female`) VALUES
('ambulance', 0, 'ambulancier', 'Ambulancier',  200, '{}', '{}'),
('ambulance', 1, 'medecin',     'Médecin',      350, '{}', '{}'),
('ambulance', 2, 'chirurgien',  'Chirurgien',   500, '{}', '{}'),
('ambulance', 3, 'chef',        'Médecin-chef', 700, '{}', '{}');

-- Grades Police (0 a 3)
INSERT IGNORE INTO `job_grades` (`job_name`, `grade`, `name`, `label`, `salary`, `skin_male`, `skin_female`) VALUES
('police', 0, 'cadet',     'Cadet',           200, '{}', '{}'),
('police', 1, 'officier',  'Officier',        350, '{}', '{}'),
('police', 2, 'sergent',   'Sergent',         500, '{}', '{}'),
('police', 3, 'chef',      'Chef de police',  700, '{}', '{}');

-- Grades Pompiers (0 a 3, neocity-pompiers)
-- ON DUPLICATE KEY UPDATE : si l'ancien grade 1 "Chef de caserne"
-- existe deja, il devient Caporal et le chef passe au grade 3,
-- sans doublon. Pense a remettre grade 3 a ton chef de caserne.
INSERT INTO `job_grades` (`job_name`, `grade`, `name`, `label`, `salary`, `skin_male`, `skin_female`) VALUES
('firefighter', 0, 'pompier', 'Pompier',         200, '{}', '{}'),
('firefighter', 1, 'caporal', 'Caporal',         350, '{}', '{}'),
('firefighter', 2, 'sergent', 'Sergent',         500, '{}', '{}'),
('firefighter', 3, 'chef',    'Chef de caserne', 700, '{}', '{}')
ON DUPLICATE KEY UPDATE
    `name` = VALUES(`name`),
    `label` = VALUES(`label`),
    `salary` = VALUES(`salary`);

-- Grades Mecano (garage via neocity_jobspawns)
INSERT IGNORE INTO `job_grades` (`job_name`, `grade`, `name`, `label`, `salary`, `skin_male`, `skin_female`) VALUES
('mechanic',    0, 'mecano',  'Mécanicien',  200, '{}', '{}'),
('mechanic',    1, 'chef',    'Chef d''atelier', 400, '{}', '{}');

-- Comptes societe (factures EMS, amendes police, coffres des chefs)
-- Necessite la ressource esx_addonaccount. Sans elle, l'argent va
-- directement au joueur qui facture / met l'amende.
INSERT IGNORE INTO `addon_account` (`name`, `label`, `shared`) VALUES
('society_ambulance', 'EMS', 1),
('society_police', 'Police', 1),
('society_firefighter', 'Pompiers', 1);

-- Items de la pharmacie EMS
INSERT IGNORE INTO `items` (`name`, `label`, `weight`, `rare`, `can_remove`) VALUES
('bandage',       'Bandage',        1, 0, 1),
('medkit',        'Kit médical',    2, 0, 1),
('defibrillator', 'Défibrillateur', 3, 0, 1);
