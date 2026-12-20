import 'package:flutter/material.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: EdgeInsets.all(8.0),
        child: Container(
          margin: EdgeInsets.all(24),
          child: Column(
            children: [
              SizedBox(height: 40),
              // SizedBox(width: double.infinity, child: Text("Let's get started")),
              Align(
                alignment: Alignment.centerLeft,
                child: Text("Let's get started"),
              ),

              Text(
                "Enter your phone number. We'll send you one time verification code to confirm your identity.",
              ),
              Row(children: [Image.asset('assets/flag.png')]),

              TextField(
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  hintText: '',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
