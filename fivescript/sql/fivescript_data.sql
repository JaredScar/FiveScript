-- Optional table for `store {var} in database` and `load {var} from database`.
-- Requires oxmysql. Run once against the server database.

CREATE TABLE IF NOT EXISTS `fivescript_data` (
  `key` VARCHAR(191) NOT NULL,
  `value` LONGTEXT NULL,
  PRIMARY KEY (`key`)
);
