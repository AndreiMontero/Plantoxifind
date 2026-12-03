def lambda_handler(event, context):
    """
    Cognito Custom Message Trigger.
    Allows customizing the email subject and HTML message for Cognito events.
    """

    # Cognito expects exactly "{####}" in the message, then replaces it after this Lambda runs.
    code_placeholder = "{####}"

    html_wrapper = """
    <!DOCTYPE html>
    <html>
    <head>
        <meta charset="UTF-8">
        <style>
            body {{
                font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
                background-color: #f7f9f6;
                margin: 0;
                padding: 0;
                color: #2c3e2e;
            }}
            .container {{
                max-width: 600px;
                margin: 40px auto;
                background-color: #ffffff;
                border-radius: 16px;
                overflow: hidden;
                box-shadow: 0 4px 20px rgba(44, 62, 46, 0.08);
            }}
            .header {{
                background-color: #2e5c3e;
                padding: 32px 20px;
                text-align: center;
            }}
            .brand-name {{
                color: #ffffff;
                margin: 0;
                font-size: 28px;
                font-weight: 600;
                letter-spacing: 0.5px;
            }}
            .content {{
                padding: 40px 30px;
                text-align: center;
            }}
            .greeting {{
                font-size: 20px;
                font-weight: 600;
                margin-bottom: 16px;
                color: #2c3e2e;
            }}
            .message {{
                font-size: 16px;
                line-height: 1.6;
                color: #4a5c4a;
                margin-bottom: 30px;
            }}
            .code-box {{
                background-color: #f0f4f1;
                border: 2px dashed #8fa892;
                border-radius: 12px;
                padding: 20px;
                margin: 0 auto 30px auto;
                max-width: 250px;
            }}
            .code {{
                font-size: 32px;
                font-weight: bold;
                letter-spacing: 8px;
                color: #2e5c3e;
                margin: 0;
            }}
            .footer {{
                background-color: #f0f4f1;
                padding: 20px;
                text-align: center;
                font-size: 13px;
                color: #8fa892;
            }}
        </style>
    </head>
    <body>
        <div class="container">
            <div class="header">
                <div class="brand-name">PlanToxiFind</div>
            </div>
            <div class="content">
                <div class="greeting">{greeting}</div>
                <div class="message">{body_text}</div>
                <div class="code-box">
                    <p class="code">{code_placeholder}</p>
                </div>
                <div class="message" style="font-size: 14px; color: #8fa892;">
                    {footer_text}
                </div>
            </div>
            <div class="footer">
                &copy; 2026 PlanToxiFind. All rights reserved.
            </div>
        </div>
    </body>
    </html>
    """

    trigger_source = event.get("triggerSource", "")

    if trigger_source == "CustomMessage_SignUp" or trigger_source == "CustomMessage_ResendCode":
        event["response"]["emailSubject"] = "Welcome to PlanToxiFind - Verify Your Email"
        event["response"]["emailMessage"] = html_wrapper.format(
            greeting="Welcome to the Community!",
            body_text="We're thrilled to have you. Please use the verification code below to verify your email address and complete your registration.",
            code_placeholder=code_placeholder,
            footer_text="If you didn't create an account with PlanToxiFind, please ignore this email.",
        )

    elif trigger_source == "CustomMessage_ForgotPassword":
        event["response"]["emailSubject"] = "PlanToxiFind - Password Reset Code"
        event["response"]["emailMessage"] = html_wrapper.format(
            greeting="Password Reset Request",
            body_text="We received a request to reset your password. Use the secure code below to set up a new password.",
            code_placeholder=code_placeholder,
            footer_text="If you didn't request a password reset, you can safely ignore this email. Your account is secure.",
        )

    elif trigger_source == "CustomMessage_AdminCreateUser":
        event["response"]["emailSubject"] = "PlanToxiFind - Your Account Has Been Created"
        event["response"]["emailMessage"] = html_wrapper.format(
            greeting="Welcome Aboard!",
            body_text="An administrator has created an account for you. Your temporary password is provided below. Please log in and change it immediately.",
            code_placeholder=code_placeholder,
            footer_text="Please keep this code secure.",
        )

    return event
