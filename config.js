const path = require('path');

require('dotenv').config();

module.exports = {
  admin: {
    username: process.env.ADMIN_USERNAME || 'admin',
    password: process.env.ADMIN_PASSWORD || '123456'
  },
  app: {
    title: process.env.SITE_TITLE || '我的导航',
    background: process.env.background || process.env.BACKGROUND || ''
  },
  storage: {
    uploadDir: process.env.UPLOAD_DIR || path.join(__dirname, 'database', 'uploads'),
    dbPath: process.env.DB_PATH || path.join(__dirname, 'database', 'nav.db'),
    backupDir: process.env.NAV_BACKUP_DIR || path.join(__dirname, 'nav-backup-repo')
  },
  r2: {
    accountId:       process.env.R2_ACCOUNT_ID       || '',
    accessKeyId:     process.env.R2_ACCESS_KEY_ID     || '',
    secretAccessKey: process.env.R2_SECRET_ACCESS_KEY || '',
    bucketName:      process.env.R2_BUCKET_NAME       || '',
    publicDomain:    process.env.R2_PUBLIC_DOMAIN     || ''
  },
  server: {
    host: process.env.HOST || '0.0.0.0',
    port: process.env.PORT || 3000,
    jwtSecret: process.env.JWT_SECRET || 'nav-item-jwt-secret-2024-secure-key'
  }
};
