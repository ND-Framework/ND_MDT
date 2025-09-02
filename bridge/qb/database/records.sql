CREATE TABLE IF NOT EXISTS `nd_mdt_records` (
	`character` VARCHAR(50) NOT NULL COLLATE utf8mb4_general_ci,
	`records` LONGTEXT DEFAULT '[]',
	PRIMARY KEY (`character`),
	CONSTRAINT `FK_nd_mdt_records_players` FOREIGN KEY (`character`) REFERENCES `players` (`citizenid`) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
