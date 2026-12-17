
ALTER TABLE `area_table`
    ADD COLUMN `ExplorationLevel` tinyint NOT NULL DEFAULT '0';

ALTER TABLE `cfg_regions`
    ADD COLUMN `Name` text NULL;

ALTER TABLE `cfg_regions_locale`
    ADD COLUMN `Name_lang` text NULL;

ALTER TABLE `character_loadout`
    ADD COLUMN `Field_1_60_1_69876_003` int NOT NULL DEFAULT '0';

ALTER TABLE `currency_types`
    ADD COLUMN `MaxQtyCurveID` int NOT NULL DEFAULT '0';

ALTER TABLE `faction`
    ADD COLUMN `RenownThresholdCurveID` int NOT NULL DEFAULT '0';

ALTER TABLE `global_curve`
    ADD COLUMN `Subtype` int NOT NULL DEFAULT '0';

ALTER TABLE `item`
    ADD COLUMN `ItemPetFoodID` int NOT NULL DEFAULT '0';

ALTER TABLE `item_set_spell`
    ADD COLUMN `Field_12_2_0_71269_004` int unsigned NOT NULL DEFAULT '0';

ALTER TABLE `item_sparse`
    ADD COLUMN `AmmunitionType` tinyint unsigned NOT NULL DEFAULT '0';

ALTER TABLE `map`
    ADD COLUMN `OceanLiquidTypeID` int NOT NULL DEFAULT '0';

ALTER TABLE `name_gen`
    ADD COLUMN `NameType` tinyint unsigned NOT NULL DEFAULT '0';

ALTER TABLE `pvp_season`
    ADD COLUMN `Field_12_2_0_71269_003` int NOT NULL DEFAULT '0';

ALTER TABLE `skill_line_ability`
    ADD COLUMN `CharacterPoints1` int NOT NULL DEFAULT '0',
    ADD COLUMN `CharacterPoints2` int NOT NULL DEFAULT '0';

ALTER TABLE `spell_duration`
    ADD COLUMN `DurationPerLevel` int NOT NULL DEFAULT '0';

ALTER TABLE `trait_currency`
    ADD COLUMN `SourcedMax` int NOT NULL DEFAULT '0';

ALTER TABLE `trait_currency_source`
    ADD COLUMN `SuperDistrictSetID` int NOT NULL DEFAULT '0';

ALTER TABLE `trait_system`
    ADD COLUMN `SpecializationID` int NOT NULL DEFAULT '0';
