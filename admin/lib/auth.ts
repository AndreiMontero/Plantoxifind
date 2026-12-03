import { Amplify } from 'aws-amplify';

export const configureAuth = () => {
    const userPoolId = process.env.NEXT_PUBLIC_USER_POOL_ID || '';
    const userPoolClientId = process.env.NEXT_PUBLIC_USER_POOL_CLIENT_ID || '';
    if (!userPoolId || !userPoolClientId) return;

    Amplify.configure({
        Auth: {
            Cognito: {
                userPoolId,
                userPoolClientId,
                signUpVerificationMethod: 'code',
            }
        }
    }, {
        ssr: true
    });
};
