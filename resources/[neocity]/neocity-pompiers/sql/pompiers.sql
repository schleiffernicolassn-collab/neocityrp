-- ===========================================================
-- Neocity Pompiers - SQL (ESX Legacy)
-- A importer dans ta base (phpMyAdmin / HeidiSQL), une seule fois.
-- Sans danger si tu l'importes deux fois ou si le job existe deja :
--   * le job et le compte societe sont en INSERT IGNORE ;
--   * les grades sont en INSERT ... ON DUPLICATE KEY UPDATE : si un
--     grade existe deja (par exemple l'ancien grade 1 "Chef de
--     caserne" du pack Neocity), son nom, son libelle et son salaire
--     sont mis a jour vers la nouvelle echelle 0 a 3, sans doublon.
-- ===========================================================

-- Job pompier
INSERT IGNORE INTO `jobs` (`name`, `label`, `whitelisted`) VALUES
('firefighter', 'Pompiers', 1);

-- Grades pompiers 0 a 3 (salaires par paie ESX)
INSERT INTO `job_grades` (`job_name`, `grade`, `name`, `label`, `salary`, `skin_male`, `skin_female`) VALUES
('firefighter', 0, 'pompier', 'Pompier',        200, '{}', '{}'),
('firefighter', 1, 'caporal', 'Caporal',        350, '{}', '{}'),
('firefighter', 2, 'sergent', 'Sergent',        500, '{}', '{}'),
('firefighter', 3, 'chef',    'Chef de caserne', 700, '{}', '{}')
ON DUPLICATE KEY UPDATE
    `name` = VALUES(`name`),
    `label` = VALUES(`label`),
    `salary` = VALUES(`salary`);

-- Compte societe (coffre du chef de caserne)
-- Necessite la ressource esx_addonaccount. Sans elle, le coffre
-- repond simplement "indisponible", le reste fonctionne.
INSERT IGNORE INTO `addon_account` (`name`, `label`, `shared`) VALUES
('society_firefighter', 'Pompiers', 1);
