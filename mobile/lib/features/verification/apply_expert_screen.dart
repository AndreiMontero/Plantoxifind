import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/services/verification_service.dart';
import '../profile/legal_content.dart';
import '../profile/legal_text_screen.dart';

class ApplyExpertScreen extends StatefulWidget {
  const ApplyExpertScreen({super.key});

  @override
  State<ApplyExpertScreen> createState() => _ApplyExpertScreenState();
}

class _ApplyExpertScreenState extends State<ApplyExpertScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _prcIdController = TextEditingController();
  String? _selectedProfession;
  XFile? _prcIdImage;
  Uint8List? _prcIdImageBytes;
  bool _agreedToExpertVerification = false;
  bool _isLoading = false;

  final List<String> _professions = [
    'Botanist',
    'Biologist',
    'Taxonomist',
    'Forestry Expert',
    'Agriculturalist',
    'Other',
  ];

  Future<void> _pickPrcIdImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 1600,
      maxHeight: 1600,
    );

    if (pickedFile != null) {
      final bytes = await pickedFile.readAsBytes();
      setState(() {
        _prcIdImage = pickedFile;
        _prcIdImageBytes = bytes;
      });
    }
  }

  Future<void> _submitApplication() async {
    if (!_formKey.currentState!.validate()) return;
    if (_prcIdImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please upload an image of your PRC ID"),
          backgroundColor: SoftModernTheme.dangerRed,
        ),
      );
      return;
    }
    if (!_agreedToExpertVerification) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please confirm your consent for expert verification"),
          backgroundColor: SoftModernTheme.dangerRed,
        ),
      );
      return;
    }
    setState(() => _isLoading = true);

    try {
      await VerificationService().submitVerificationRequest(
        fullName: _fullNameController.text.trim(),
        prcIdNumber: _prcIdController.text.trim(),
        profession: _selectedProfession!,
        prcIdImage: _prcIdImage!,
      );

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text("Application Submitted"),
            content: const Text(
              "Your application has been received. Our team will review your PRC ID and update your status within 24-48 hours.",
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop(); // Close dialog
                  Navigator.of(context).pop(); // Go back to profile
                },
                child: const Text(
                  "OK",
                  style: TextStyle(color: SoftModernTheme.forestGreen),
                ),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error: ${e.toString()}"),
            backgroundColor: SoftModernTheme.dangerRed,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _prcIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Apply as Expert")),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Form(
              key: _formKey,
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Info
              const Text(
                "Join our Expert Community",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: SoftModernTheme.textDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Verify your credentials to help identify toxic plants and keep the community safe.",
                style: TextStyle(
                  color: SoftModernTheme.textGrey.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 24),

              // Form Fields
              TextFormField(
                controller: _fullNameController,
                decoration: const InputDecoration(
                  labelText: "Full Name (as on ID)",
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (value) => value!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _prcIdController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: "PRC ID Number",
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (value) => value!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                initialValue: _selectedProfession,
                decoration: const InputDecoration(
                  labelText: "Profession",
                  prefixIcon: Icon(Icons.work_outline),
                ),
                items: _professions.map((prof) {
                  return DropdownMenuItem(value: prof, child: Text(prof));
                }).toList(),
                onChanged: (val) => setState(() => _selectedProfession = val),
                validator: (value) => value == null ? "Required" : null,
              ),
              const SizedBox(height: 24),

              // ID Upload Section
              const Text(
                "Upload PRC ID / License",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 6),
              Text(
                "Your PRC ID number and license image will be used only to verify your expert eligibility. Only authorized admins can review this information.",
                style: TextStyle(
                  color: SoftModernTheme.textGrey.withValues(alpha: 0.8),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),

              InkWell(
                onTap: _pickPrcIdImage,
                child: Container(
                  height: 200,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.grey.shade300,
                      style: BorderStyle.solid,
                    ),
                    image: _prcIdImageBytes != null
                        ? DecorationImage(
                            image: MemoryImage(_prcIdImageBytes!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: _prcIdImage == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_a_photo,
                              size: 40,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "Tap to upload photo",
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ],
                        )
                      : null,
                ),
              ),
              if (_prcIdImage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: TextButton.icon(
                    onPressed: _pickPrcIdImage,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text("Change Photo"),
                  ),
                ),

              const SizedBox(height: 24),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: _agreedToExpertVerification,
                    activeColor: SoftModernTheme.forestGreen,
                    onChanged: (v) {
                      setState(() => _agreedToExpertVerification = v ?? false);
                    },
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text.rich(
                        TextSpan(
                          style: TextStyle(
                            fontSize: 13,
                            color: SoftModernTheme.textGrey.withValues(
                              alpha: 0.9,
                            ),
                            height: 1.35,
                          ),
                          children: [
                            const TextSpan(
                              text:
                                  "I consent to PlanToxiFind collecting and reviewing my PRC ID number and PRC ID/license image only for expert credential verification, account role decisions, security checks, and audit purposes. I agree to the ",
                            ),
                            TextSpan(
                              text: "Privacy Policy",
                              style: const TextStyle(
                                color: SoftModernTheme.forestGreen,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.underline,
                              ),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => LegalTextScreen(
                                      title: "Privacy Policy",
                                      sections: getPrivacyPolicy(),
                                    ),
                                  ),
                                ),
                            ),
                            const TextSpan(text: " and "),
                            TextSpan(
                              text: "Terms of Service",
                              style: const TextStyle(
                                color: SoftModernTheme.forestGreen,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.underline,
                              ),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => LegalTextScreen(
                                      title: "Terms of Service",
                                      sections: getTermsOfService(),
                                    ),
                                  ),
                                ),
                            ),
                            const TextSpan(text: "."),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Submit Button
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isLoading || !_agreedToExpertVerification
                      ? null
                      : _submitApplication,
                  style: FilledButton.styleFrom(
                    backgroundColor: SoftModernTheme.forestGreen,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          "Submit Application",
                          style: TextStyle(fontSize: 16),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);
}
}
