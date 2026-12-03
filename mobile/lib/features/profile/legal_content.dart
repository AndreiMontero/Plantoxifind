import 'legal_text_screen.dart';

List<LegalSection> getTermsOfService() {
  return const [
    LegalSection(
      heading: '',
      body: 'PlanToxiFind Terms of Service',
    ),
    LegalSection(
      heading: '1. Acceptance of Terms',
      body:
          'By accessing and using the PlanToxiFind system, users agree to comply with the Terms and Conditions. If you do not agree with any part of these terms, you must discontinue use of the system immediately.',
    ),
    LegalSection(
      heading: '2. Description of Service',
      body:
          'PlanToxiFind is a plant identification and toxicity information system designed to assist users in recognizing plant species and determining potential toxicity risks. The system features a database that is continuously updated as users submit plants that are not included in the original datasets. These user-submitted entries are reviewed and validated under the supervision of experts to ensure the accuracy and reliability of the information.',
    ),
    LegalSection(
      heading: '3. User Responsibilities',
      body:
          'Users agree to:\n\n• Use the system only for lawful and educational purposes.\n• Provide accurate input when using the system (e.g., plant images or data), avoid posting anything that is not relevant to plants.\n• Avoid misuse, including attempting to disrupt or manipulate the system.',
    ),
    LegalSection(
      heading: '4. Accuracy of Information',
      body:
          'While PlanToxiFind strives to provide accurate and up to date information, the system does not guarantee the completeness, reliability, or accuracy of all results. Plant identification and toxicity assessments are based on available data and may not always be correct.',
    ),
    LegalSection(
      heading: '5. Medical and Safety Disclaimer',
      body:
          'The information provided by PlanToxiFind is for educational purposes only and should not be considered medical or professional advice. Users should consult qualified professionals (e.g., doctors, botanists, or toxicologists) before making decisions related to plant toxicity or health concerns.',
    ),
    LegalSection(
      heading: '6. Limitation of Liability',
      body:
          'The developers of PlanToxiFind shall not be held liable for any direct, indirect, incidental, or consequential damages resulting from:\n\n• Misidentification of plants\n• Misuse of the system\n• Solely reliance on the information provided and not double checking',
    ),
    LegalSection(
      heading: '7. Data Privacy',
      body:
          'PlanToxiFind may collect limited user data (such as uploaded images or usage logs) solely for system improvement and research purposes. All collected data will be handled in accordance with applicable data privacy regulations.',
    ),
    LegalSection(
      heading: '8. Intellectual Property',
      body:
          'All content, including software, design, and datasets used in PlanToxiFind, are the intellectual property of the developers unless otherwise stated.',
    ),
    LegalSection(
      heading: '9. System Availability',
      body:
          'The developers do not guarantee uninterrupted access to the system. Maintenance, updates, or technical issues may temporarily affect availability.',
    ),
    LegalSection(
      heading: '10. Modifications to Terms',
      body:
          'The developers reserve the right to update or modify these Terms and Conditions at any time. We will make reasonable efforts to provide a notice prior to any new terms taking effect. What constitutes a material change will be determined at our sole discretion. Continued use of the system after changes constitutes acceptance of the revised terms.',
    ),
    LegalSection(
      heading: '11. Termination',
      body:
          'Access to PlanToxiFind may be suspended or terminated if a user violates these terms or engages in harmful or abusive behavior toward the system.',
    ),
    LegalSection(
      heading: '12. Governing Law',
      body:
          'These Terms and Conditions shall be governed by and interpreted in accordance with the Philippines laws where the system is developed and used.',
    ),
    LegalSection(
      heading: '',
      body:
          'By using PlanToxiFind, you acknowledge that you have read, understood, and agreed to these Terms and Conditions.',
    ),
  ];
}

List<LegalSection> getPrivacyPolicy() {
  return const [
    LegalSection(
      heading: '',
      body: 'Privacy Policy for PlanToxiFind\nLast updated: May 20, 2026',
    ),
    LegalSection(
      heading: 'Data Collection and Purpose',
      body:
          'This Privacy Policy outlines how PlanToxiFind ("we," "us," or "our") collects and uses personally identifiable user information ("Personal Data") and non-personally identifiable user information ("Anonymous Data") when you use our mobile application and related services.\n\nPlease read this policy carefully before using the system.\n\nData collected by PlanToxiFind will only be used for the purposes outlined in this policy. Any changes in the purpose of data collection will be communicated to users, and consent will be obtained when required.\n\nThis Privacy Policy does not apply to third-party services or external websites linked within the system. Users are encouraged to review their respective privacy policies.',
    ),
    LegalSection(
      heading: 'What We Collect',
      body:
          'PlanToxiFind collects both Anonymous Data and Personal Data in accordance with system functionality and research objectives.',
    ),
    LegalSection(
      heading: 'Anonymous Data',
      body:
          'Anonymous Data refers to information that does not directly identify a user. This data is primarily used for system improvement, analytics, and machine learning enhancement.\n\nThis includes:\n\n• Plant images submitted for identification (when not linked to user identity)\n• Model prediction outputs (e.g., plant species and toxicity classification)\n• Application usage logs (e.g., scan frequency, feature usage)\n• Device information (e.g., device type, operating system)\n• Timestamps (date and time of usage)\n• System performance data (e.g., response time, accuracy rates)\n• Crash reports and error logs\n• General or non-precise location data (if enabled)\n\nAnonymous Data is processed in a way that prevents identification of individual users.',
    ),
    LegalSection(
      heading: 'Personal Data',
      body:
          'Personal Data refers to information that can identify an individual, either directly or indirectly.\n\nThis includes:\n\n• Name (if provided or required for account creation)\n• Email address (for login, communication, or feedback)\n• Account credentials (i.e. usernames and passwords which are stored securely)\n• PRC ID number and PRC ID or license image, collected only when a user applies for expert verification\n• User-submitted data or contributions that may contain identifiable information\n• Communication data (messages, feedback, or inquiries)\n\nPersonal Data is collected only when necessary and with user awareness.',
    ),
    LegalSection(
      heading: 'How We Use Your Data — Anonymous Data',
      body:
          'Anonymous Data is used for:\n\n• Improving plant identification accuracy through machine learning models (e.g., CNN)\n• Analyzing system performance and user interaction\n• Supporting research and development',
    ),
    LegalSection(
      heading: 'How We Use Your Data — Personal Data',
      body:
          'Personal Data is used for:\n\n• Managing user accounts and authentication\n• Responding to user inquiries and feedback\n• Sending system-related notifications or updates\n• Verifying expert credentials and deciding whether to grant, reject, or audit expert account roles\n• Supporting expert validation and user-submitted reports\n• Ensuring system security and integrity\n\nPRC ID numbers and PRC ID or license images are used only for expert credential verification and related account role decisions, security checks, and audit purposes. These details are reviewed only by authorized administrators.\n\nPersonal Data is treated as confidential and will not be disclosed without user consent, except when required by law.',
    ),
    LegalSection(
      heading: 'Data Security',
      body:
          'We prioritize the protection of both Personal and Anonymous Data. PlanToxiFind implements appropriate security measures such as:\n\n• Secure data storage systems\n• Access control mechanisms\n• Protection against unauthorized access, disclosure, or misuse\n\nHowever, no method of transmission over the Internet is completely secure. Users acknowledge and accept this risk.',
    ),
    LegalSection(
      heading: 'Data Retention',
      body:
          'Personal Data is retained only as long as necessary for its intended purpose or until the user requests deletion.\n\nAnonymous and anonymized data may be retained for research, analytics, and system improvement.\n\nPeriodic data review and secure deletion practices are implemented.',
    ),
    LegalSection(
      heading: 'Data Breach',
      body:
          'In the event of a data breach:\n\n• Immediate measures will be taken to contain and assess the incident\n• Affected users will be notified when necessary\n• The incident will be managed by the developers',
    ),
    LegalSection(
      heading: 'Your Rights',
      body:
          'Users are granted rights under Philippine law, including:\n\n• Right to access personal data\n• Right to correct inaccurate or outdated information\n• Right to request deletion of data\n• Right to withdraw consent\n\nRequests may be submitted through the system administrators or developers.',
    ),
    LegalSection(
      heading: 'Children',
      body:
          'PlanToxiFind does not knowingly collect Personal Data from children under the age of 13 without parental or guardian consent.',
    ),
    LegalSection(
      heading: 'Privacy Policy Changes',
      body:
          'We reserve the right to update this Privacy Policy. Users will be informed of significant changes beforehand, and continued use of the system constitutes acceptance.',
    ),
    LegalSection(
      heading: 'Contact Us',
      body:
          'For any questions, concerns, or requests regarding this Privacy Policy, users may contact the developers through the official communication channels provided within the system or by email: planttoxifind@gmail.com',
    ),
    LegalSection(
      heading: '',
      body:
          'By using PlanToxiFind, you acknowledge that you have read, understood, and agreed to this Privacy Policy.',
    ),
  ];
}
