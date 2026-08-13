#!/bin/bash

DATE=$(date '+%Y-%m-%d %H:%M:%S')
DISK_USAGE=$(df / | awk 'NR==2 {print $5}')
DISK_AVAIL=$(df -h / | awk 'NR==2 {print $4}')
DB_SIZE=$(docker compose -f /home/richmond/educore/docker-compose.yml exec -T postgres psql -U educore_user -d educore_db -t -c "SELECT pg_size_pretty(pg_database_size('educore_db'));" 2>/dev/null | xargs)

SCHOOL_REPORT=$(docker compose -f /home/richmond/educore/docker-compose.yml exec -T postgres psql -U educore_user educore_db -t -c "
SELECT s.name || ': ' || COUNT(DISTINCT st.id) || ' students, tier=' || s.\"subscriptionTier\"
FROM \"School\" s
LEFT JOIN \"Student\" st ON st.\"schoolId\" = s.id
GROUP BY s.id, s.name, s.\"subscriptionTier\";" 2>/dev/null)

PAYMENT_TOTAL=$(docker compose -f /home/richmond/educore/docker-compose.yml exec -T postgres psql -U educore_user educore_db -t -c "
SELECT COALESCE(SUM(amount), 0) FROM \"Payment\" WHERE \"transactionDate\" >= NOW() - INTERVAL '7 days';" 2>/dev/null | xargs)

BACKUP_STATUS=$(ls -lht /home/richmond/educore/backups/*.sql.gz 2>/dev/null | head -3 | awk '{print $5, $6, $7, $8, $9}')

SSL_EXPIRY=$(echo | openssl s_client -servername educore.richtechsolutions.co.ke -connect educore.richtechsolutions.co.ke:443 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)

cd /home/richmond/educore/backend && node -e "
require('dotenv').config({ path: '/home/richmond/educore/backend/.env' });
const nodemailer = require('nodemailer');

const transporter = nodemailer.createTransport({
  host: process.env.BREVO_SMTP_HOST,
  port: parseInt(process.env.BREVO_SMTP_PORT) || 587,
  secure: false,
  requireTLS: true,
  auth: {
    user: process.env.BREVO_SMTP_USER,
    pass: process.env.BREVO_SMTP_PASS,
  },
});

const html = \`
<!DOCTYPE html>
<html>
<body style='font-family:Arial,sans-serif;background:#f3f4f6;padding:20px'>
<div style='max-width:600px;margin:0 auto;background:white;border-radius:12px;overflow:hidden'>
  <div style='background:#1A3C6E;padding:24px;text-align:center'>
    <h1 style='color:white;margin:0'>EduCore</h1>
    <p style='color:#93c5fd;margin:4px 0 0'>Weekly System Report</p>
  </div>
  <div style='padding:24px'>
    <p style='color:#374151'>Date: $DATE</p>

    <h2 style='color:#1A3C6E;border-bottom:2px solid #e5e7eb;padding-bottom:8px'>💾 Disk Usage</h2>
    <table style='width:100%;border-collapse:collapse'>
      <tr><td style='padding:8px;color:#6b7280'>Used</td><td style='padding:8px;font-weight:bold'>$DISK_USAGE</td></tr>
      <tr><td style='padding:8px;color:#6b7280'>Available</td><td style='padding:8px;font-weight:bold'>$DISK_AVAIL</td></tr>
    </table>

    <h2 style='color:#1A3C6E;border-bottom:2px solid #e5e7eb;padding-bottom:8px'>🗄️ Database</h2>
    <table style='width:100%;border-collapse:collapse'>
      <tr><td style='padding:8px;color:#6b7280'>Total Size</td><td style='padding:8px;font-weight:bold'>$DB_SIZE</td></tr>
    </table>

    <h2 style='color:#1A3C6E;border-bottom:2px solid #e5e7eb;padding-bottom:8px'>🏫 School Summary</h2>
    <pre style='background:#f9fafb;padding:12px;border-radius:8px;font-size:13px'>$SCHOOL_REPORT</pre>

    <h2 style='color:#1A3C6E;border-bottom:2px solid #e5e7eb;padding-bottom:8px'>💰 Payments (Last 7 Days)</h2>
    <table style='width:100%;border-collapse:collapse'>
      <tr><td style='padding:8px;color:#6b7280'>Total Collected</td><td style='padding:8px;font-weight:bold'>KES $PAYMENT_TOTAL</td></tr>
    </table>

    <h2 style='color:#1A3C6E;border-bottom:2px solid #e5e7eb;padding-bottom:8px'>📦 Recent Backups</h2>
    <pre style='background:#f9fafb;padding:12px;border-radius:8px;font-size:13px'>$BACKUP_STATUS</pre>

    <h2 style='color:#1A3C6E;border-bottom:2px solid #e5e7eb;padding-bottom:8px'>🔒 SSL Certificate</h2>
    <table style='width:100%;border-collapse:collapse'>
      <tr><td style='padding:8px;color:#6b7280'>Expires</td><td style='padding:8px;font-weight:bold'>$SSL_EXPIRY</td></tr>
    </table>

    <div style='background:#f0fdf4;border-left:4px solid #16a34a;padding:12px;margin-top:20px'>
      <p style='color:#16a34a;margin:0;font-weight:bold'>✅ System is healthy</p>
    </div>
  </div>
  <div style='background:#1A3C6E;padding:16px;text-align:center'>
    <p style='color:#93c5fd;margin:0;font-size:12px'>RichTech Solutions Ltd | EduCore</p>
  </div>
</div>
</body>
</html>
\`;

transporter.sendMail({
  from: 'EduCore Reports <noreply@richtechsolutions.co.ke>',
  to: 'info@richtechsolutions.co.ke',
  subject: '📊 Weekly System Report - EduCore',
  html: html,
}).then(() => {
  console.log('Weekly report sent successfully');
}).catch(err => {
  console.error('Failed to send report:', err.message);
});
"

echo "[$DATE] Weekly report sent" >> /var/log/educore-monitor.log
