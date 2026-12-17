-- Synthetic local exploration character for a fresh sandbox.
-- The world console must create sandbox@local before this file is imported.

INSERT INTO characters.characters
    (guid, account, name, race, class, gender, level, xp, money,
     map, instance_id, position_x, position_y, position_z, orientation,
     taximask, createTime, cinematic, zone, online, death_expire_time,
     health, power1, extra_flags, playerFlags, lastLoginBuild, transmogOutfitEquippedId)
SELECT 1, a.id, 'Explorer', 1, 1, 0, 100, 0, 0,
       0, 0, -8949.95, -132.497, 83.4272, 0,
       '', UNIX_TIMESTAMP(), 1, 9, 0, 0,
       92440, 0, 1, 8, 71330, 2
FROM auth.account a
JOIN auth.battlenet_accounts b ON a.battlenet_account = b.id
WHERE b.email = 'SANDBOX@LOCAL'
  AND NOT EXISTS (SELECT 1 FROM characters.characters WHERE guid = 1);

INSERT INTO characters.character_select_screen_equipment_cache (guid)
SELECT 1 WHERE EXISTS (SELECT 1 FROM characters.characters WHERE guid = 1 AND name = 'Explorer')
ON DUPLICATE KEY UPDATE guid = VALUES(guid);

INSERT INTO characters.character_homebind (guid, mapId, zoneId, posX, posY, posZ, orientation)
SELECT guid, 0, 9, -8949.95, -132.497, 83.4272, 0
FROM characters.characters WHERE guid = 1 AND name = 'Explorer'
ON DUPLICATE KEY UPDATE guid = VALUES(guid);

INSERT INTO characters.character_spell (guid, spell, active, disabled)
SELECT guid, 668, 1, 0 FROM characters.characters WHERE guid = 1 AND name = 'Explorer'
ON DUPLICATE KEY UPDATE guid = VALUES(guid);

INSERT INTO characters.character_skills (guid, skill, value, max, professionSlot)
SELECT c.guid, seed.skill, seed.value, seed.max, 0
FROM characters.characters c
JOIN (
    SELECT 43 skill, 500 value, 500 max UNION ALL
    SELECT 44, 500, 500 UNION ALL SELECT 45, 500, 500 UNION ALL
    SELECT 46, 500, 500 UNION ALL SELECT 54, 500, 500 UNION ALL
    SELECT 55, 500, 500 UNION ALL SELECT 95, 500, 500 UNION ALL
    SELECT 98, 300, 300 UNION ALL SELECT 136, 500, 500 UNION ALL
    SELECT 160, 500, 500 UNION ALL SELECT 162, 500, 500 UNION ALL
    SELECT 172, 500, 500 UNION ALL SELECT 173, 500, 500 UNION ALL
    SELECT 183, 500, 500 UNION ALL SELECT 226, 500, 500 UNION ALL
    SELECT 229, 500, 500 UNION ALL SELECT 293, 1, 1 UNION ALL
    SELECT 413, 1, 1 UNION ALL SELECT 414, 1, 1 UNION ALL
    SELECT 415, 1, 1 UNION ALL SELECT 433, 1, 1 UNION ALL
    SELECT 473, 500, 500 UNION ALL SELECT 754, 500, 500 UNION ALL
    SELECT 777, 1, 500 UNION ALL SELECT 810, 1, 500 UNION ALL
    SELECT 840, 500, 500 UNION ALL SELECT 934, 1, 500 UNION ALL
    SELECT 1830, 1, 75 UNION ALL SELECT 2727, 1, 500 UNION ALL
    SELECT 2817, 500, 500 UNION ALL SELECT 2902, 1, 500
) seed ON c.guid = 1 AND c.name = 'Explorer'
ON DUPLICATE KEY UPDATE guid = VALUES(guid);

INSERT INTO characters.character_transmog_outfit (guid, transmogOutfitId, name, icon, situationsEnabled)
SELECT guid, 2, 'Outfit 1', 134400, 0 FROM characters.characters WHERE guid = 1 AND name = 'Explorer'
ON DUPLICATE KEY UPDATE guid = VALUES(guid);
INSERT INTO characters.character_transmog_outfit (guid, transmogOutfitId, name, icon, situationsEnabled)
SELECT guid, 3, 'Outfit 2', 134400, 0 FROM characters.characters WHERE guid = 1 AND name = 'Explorer'
ON DUPLICATE KEY UPDATE guid = VALUES(guid);

INSERT INTO auth.realmcharacters (acctid, realmid, numchars)
SELECT a.id, 1, COUNT(c.guid)
FROM auth.account a
JOIN auth.battlenet_accounts b ON a.battlenet_account = b.id
LEFT JOIN characters.characters c ON c.account = a.id
WHERE b.email = 'SANDBOX@LOCAL'
GROUP BY a.id
ON DUPLICATE KEY UPDATE numchars = VALUES(numchars);

INSERT INTO auth.account_last_played_character
    (accountId, region, battlegroup, realmId, characterName, characterGUID, lastPlayedTime)
SELECT a.id, 1, 1, 1, c.name, c.guid, UNIX_TIMESTAMP()
FROM auth.account a
JOIN auth.battlenet_accounts b ON a.battlenet_account = b.id
JOIN characters.characters c ON c.account = a.id AND c.name = 'Explorer'
WHERE b.email = 'SANDBOX@LOCAL'
ON DUPLICATE KEY UPDATE characterName = VALUES(characterName),
    characterGUID = VALUES(characterGUID), lastPlayedTime = VALUES(lastPlayedTime);

INSERT INTO world.game_tele (position_x, position_y, position_z, orientation, map, name)
SELECT -5780, 1250, 220, 0, 3051, 'midnight_worldcore_43_29_3051'
WHERE NOT EXISTS (SELECT 1 FROM world.game_tele WHERE name = 'midnight_worldcore_43_29_3051');
INSERT INTO world.game_tele (position_x, position_y, position_z, orientation, map, name)
SELECT 4000, -800, 715.614, 0, 3232, 'midnight_grid_24_33_3232'
WHERE NOT EXISTS (SELECT 1 FROM world.game_tele WHERE name = 'midnight_grid_24_33_3232');
