const speakeasy = require('speakeasy');



const TOTP_SECRET = process.env.TOTP_SECRET;

const GITHUB_PAT = process.env.GITHUB_PAT;

exports.handler = async function(event, context) {
    if (event.httpMethod !== 'POST') {
        return {
            statusCode: 405,
            body: JSON.stringify({ error: 'Method Not Allowed' })
        };
    }

    try {
        const { token } = JSON.parse(event.body);
        
        console.log(`Validating OTP: ${token}`);
        
        const verified = speakeasy.totp.verify({
            secret: TOTP_SECRET,
            encoding: 'base32',
            token: token,
            window: 1
        });
        
        if (verified) {
            console.log('OTP validation successful');
            return {
                statusCode: 200,
                body: JSON.stringify({ 
                    valid: true,
                    github_token: GITHUB_PAT 
                })
            };
        } else {
            console.log('OTP validation failed');
            return {
                statusCode: 401,
                body: JSON.stringify({ 
                    valid: false,
                    error: 'Invalid OTP token'
                })
            };
        }
    } catch (error) {
        console.error('Server error:', error);
        return {
            statusCode: 500,
            body: JSON.stringify({ error: 'Internal Server Error' })
        };
    }
};