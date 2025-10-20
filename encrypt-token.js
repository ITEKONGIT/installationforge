const crypto = require('crypto');

// Run this once to encrypt your GitHub token
// Usage: node encrypt-token.js YOUR_ENCRYPTION_KEY YOUR_GITHUB_PAT

const ENCRYPTION_KEY = process.argv[2];
const GITHUB_PAT = process.argv[3];

if (!ENCRYPTION_KEY || !GITHUB_PAT) {
    console.error('Usage: node encrypt-token.js <ENCRYPTION_KEY> <GITHUB_PAT>');
    console.error('\nExample:');
    console.error('node encrypt-token.js a1b2c3d4e5f6... github_pat_xxxxxxx');
    console.error('\nGet ENCRYPTION_KEY from the .env file generated during user setup');
    process.exit(1);
}

const keyBuffer = Buffer.from(ENCRYPTION_KEY, 'hex');
const iv = crypto.randomBytes(16);
const cipher = crypto.createCipheriv('aes-256-gcm', keyBuffer, iv);

let encrypted = cipher.update(GITHUB_PAT, 'utf8', 'hex');
encrypted += cipher.final('hex');
const tag = cipher.getAuthTag();

const result = Buffer.concat([iv, tag, Buffer.from(encrypted, 'hex')]).toString('hex');
console.log('\n=== ENCRYPTED GITHUB TOKEN ===');
console.log(result);
console.log('\n=== ADD THIS TO NETLIFY ===');
console.log('1. Go to Netlify dashboard → Site settings → Environment variables');
console.log('2. Add variable: ENCRYPTED_GH_TOKEN = ' + result);
console.log('3. Redeploy your site\n');