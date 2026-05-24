import 'package:flutter/material.dart';
import 'package:calculator_lock/services/storage_service.dart';
import 'package:calculator_lock/screens/calculator_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  String _enteredCode = '';
  String _firstCode = '';
  bool _isConfirming = false;
  String _message = 'Set a 4-digit passcode';

  void _onKeyPress(String val) {
    if (_enteredCode.length < 4) {
      setState(() {
        _enteredCode += val;
      });
    }

    if (_enteredCode.length == 4) {
      Future.delayed(const Duration(milliseconds: 200), () {
        _handlePasscodeSubmit();
      });
    }
  }

  void _onBackspace() {
    if (_enteredCode.isNotEmpty) {
      setState(() {
        _enteredCode = _enteredCode.substring(0, _enteredCode.length - 1);
      });
    }
  }

  void _handlePasscodeSubmit() async {
    if (!_isConfirming) {
      // First entry done, go to confirmation
      setState(() {
        _firstCode = _enteredCode;
        _enteredCode = '';
        _isConfirming = true;
        _message = 'Confirm your passcode';
      });
    } else {
      // Confirm entry
      if (_enteredCode == _firstCode) {
        // Matches! Save and go to calculator
        await StorageService.setPasscode(_enteredCode);
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (context) => const CalculatorScreen()),
          );
        }
      } else {
        // Doesn't match! Reset
        setState(() {
          _enteredCode = '';
          _firstCode = '';
          _isConfirming = false;
          _message = 'Passcodes do not match. Set passcode';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Passcodes do not match. Please try again.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Premium dark design system colors
    final backgroundColor = Color(0xFF121214);
    final cardColor = Color(0xFF1E1E24);
    final primaryColor = Colors.deepPurpleAccent;

    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            // Title & Icon
            Icon(Icons.lock_outline, size: 64, color: primaryColor),
            const SizedBox(height: 24),
            Text(
              'Calculator Vault',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _message,
              style: TextStyle(fontSize: 16, color: Colors.grey[400]),
            ),
            const SizedBox(height: 40),

            // Passcode Dots Indicator
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (index) {
                bool isFilled = index < _enteredCode.length;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isFilled ? primaryColor : Colors.transparent,
                    border: Border.all(
                      color: isFilled ? primaryColor : Colors.grey[600]!,
                      width: 2,
                    ),
                  ),
                );
              }),
            ),

            const Spacer(),

            // Keypad
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(32),
                  topRight: Radius.circular(32),
                ),
              ),
              child: Column(
                children: [
                  for (var row in [
                    ['1', '2', '3'],
                    ['4', '5', '6'],
                    ['7', '8', '9']
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: row.map((val) => _buildKeypadButton(val)).toList(),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Reset button
                        _buildActionButton(
                          icon: Icons.refresh,
                          onPressed: () {
                            setState(() {
                              _enteredCode = '';
                              _firstCode = '';
                              _isConfirming = false;
                              _message = 'Set a 4-digit passcode';
                            });
                          },
                        ),
                        _buildKeypadButton('0'),
                        // Backspace button
                        _buildActionButton(
                          icon: Icons.backspace_outlined,
                          onPressed: _onBackspace,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKeypadButton(String label) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _onKeyPress(label),
        borderRadius: BorderRadius.circular(40),
        child: Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.grey[800]!, width: 1),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({required IconData icon, required VoidCallback onPressed}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(40),
        child: Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 26,
            color: Colors.grey[300],
          ),
        ),
      ),
    );
  }
}
