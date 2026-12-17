INSERT INTO `auth`.`build_info` (`build`, `majorVersion`, `minorVersion`, `bugfixVersion`, `hotfixVersion`)
VALUES (71330, 12, 2, 0, NULL)
ON DUPLICATE KEY UPDATE `majorVersion` = 12, `minorVersion` = 2, `bugfixVersion` = 0, `hotfixVersion` = NULL;

INSERT INTO `auth`.`build_auth_key` (`build`, `platform`, `arch`, `type`, `key`)
VALUES (71330, 'Win', 'x64', 'WoWT', 0x179D3DC3235629D07113A9B3867F97A7)
ON DUPLICATE KEY UPDATE `key` = 0x179D3DC3235629D07113A9B3867F97A7;

UPDATE `auth`.`realmlist`
SET `address` = '127.0.0.1', `localAddress` = '127.0.0.1', `localSubnetMask` = '255.255.255.0', `gamebuild` = 71330
WHERE `id` = 1;

ALTER TABLE `auth`.`realmlist` CHANGE `gamebuild` `gamebuild` int unsigned NOT NULL DEFAULT '71330';
ALTER TABLE `hotfixes`.`map` ADD COLUMN IF NOT EXISTS `OceanLiquidTypeID` int NOT NULL DEFAULT '0';
