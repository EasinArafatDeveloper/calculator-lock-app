import 'package:flutter/material.dart';
import 'package:calculator_lock/services/storage_service.dart';
import 'package:calculator_lock/screens/vault_screen.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  String _display = '0';
  String _equation = '';
  bool _shouldReset = false;

  void _onButtonPressed(String value) {
    if (value == 'AC') {
      setState(() {
        _display = '0';
        _equation = '';
      });
      return;
    }

    if (value == '=') {
      _checkPasscodeAndCalculate();
      return;
    }

    // Handles backspace or clearing last character
    if (value == '⌫') {
      setState(() {
        if (_display.length > 1) {
          _display = _display.substring(0, _display.length - 1);
        } else {
          _display = '0';
        }
      });
      return;
    }

    // Handles operators (+, -, ×, ÷)
    if (value == '+' || value == '-' || value == '×' || value == '÷') {
      setState(() {
        _equation = _display + ' ' + value + ' ';
        _shouldReset = true;
      });
      return;
    }

    // Handles decimal point
    if (value == '.') {
      if (_display.contains('.')) return;
      setState(() {
        _display += '.';
      });
      return;
    }

    // Numbers input
    setState(() {
      if (_display == '0' || _shouldReset) {
        _display = value;
        _shouldReset = false;
      } else {
        _display += value;
      }
    });
  }

  void _checkPasscodeAndCalculate() async {
    // 1. Check if the current display matches the passcode
    final savedPasscode = await StorageService.getPasscode();
    
    // If passcode matches (e.g. '1234')
    if (_display == savedPasscode && savedPasscode != null) {
      // Clear input and unlock vault!
      setState(() {
        _display = '0';
        _equation = '';
      });
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => const VaultScreen()),
        );
      }
      return;
    }

    // 2. Perform regular calculator arithmetic
    if (_equation.isEmpty) return;

    final parts = _equation.split(' ');
    if (parts.length < 3) return;

    final double val1 = double.tryParse(parts[0]) ?? 0;
    final String op = parts[1];
    final double val2 = double.tryParse(_display) ?? 0;

    double result = 0;
    switch (op) {
      case '+':
        result = val1 + val2;
        break;
      case '-':
        result = val1 - val2;
        break;
      case '×':
        result = val1 * val2;
        break;
      case '÷':
        result = val2 == 0 ? 0 : val1 / val2;
        break;
    }

    setState(() {
      _display = _formatResult(result);
      _equation = '';
      _shouldReset = true;
    });
  }

  String _formatResult(double val) {
    if (val == val.toInt()) {
      return val.toInt().toString();
    }
    return val.toStringAsFixed(4).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }

  @override
  Widget build(BuildContext context) {
    // Elegant Dark Theme (reminiscent of iOS/Material calculator)
    final backgroundColor = const Color(0xFF0F0F11);
    final displayColor = const Color(0xFF1E1E24);
    
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // Displays Section
            Expanded(
              flex: 3,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                alignment: Alignment.bottomRight,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _equation,
                      style: TextStyle(
                        fontSize: 24,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      reverse: true,
                      child: Text(
                        _display,
                        style: const TextStyle(
                          fontSize: 64,
                          fontWeight: FontWeight.w300,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Keypad Section
            Expanded(
              flex: 7,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: displayColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(32),
                    topRight: Radius.circular(32),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildButton('AC', color: Colors.grey[800], textColor: Colors.redAccent),
                        _buildButton('⌫', color: Colors.grey[800]),
                        _buildButton('%', color: Colors.grey[800]),
                        _buildButton('÷', color: Colors.deepPurpleAccent),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildButton('7'),
                        _buildButton('8'),
                        _buildButton('9'),
                        _buildButton('×', color: Colors.deepPurpleAccent),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildButton('4'),
                        _buildButton('5'),
                        _buildButton('6'),
                        _buildButton('-', color: Colors.deepPurpleAccent),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildButton('1'),
                        _buildButton('2'),
                        _buildButton('3'),
                        _buildButton('+', color: Colors.deepPurpleAccent),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildButton('0', isWide: true),
                        _buildButton('.'),
                        _buildButton('=', color: Colors.orangeAccent),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildButton(String label, {Color? color, Color? textColor, bool isWide = false}) {
    final defaultBg = const Color(0xFF2C2C35);
    final double size = 74;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _onButtonPressed(label),
        borderRadius: BorderRadius.circular(40),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          width: isWide ? (size * 2) + 16 : size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40),
            color: color ?? defaultBg,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w500,
              color: textColor ?? Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
