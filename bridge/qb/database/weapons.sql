CREATE TABLE IF NOT EXISTS `nd_mdt_weapons` (
    `id` INT(11) NOT NULL AUTO_INCREMENT,
	`character` VARCHAR(50) NOT NULL COLLATE utf8mb4_general_ci,
	`weapon` VARCHAR(50) DEFAULT NULL,
	`serial` VARCHAR(50) DEFAULT NULL,
	`owner_name` VARCHAR(100) DEFAULT NULL,
	`stolen` INT(1) DEFAULT '0',
	PRIMARY KEY (`id`),
    INDEX `FK_nd_mdt_weapons_players` (`character`) USING BTREE,
    CONSTRAINT `FK_nd_mdt_weapons_players` FOREIGN KEY (`character`) REFERENCES `players` (`citizenid`) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;