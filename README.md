Mastermind Swift Client
=======================

This is a simple command-line client written in Swift to play the game of Mastermind via a web API. It allows you to start a new game, submit guesses, and receive feedback until you either crack the code or decide to exit.

Prerequisites
-------------

*   **macOS or Linux:** A system with Swift installed.
    
*   **Swift Compiler:** Version 5.5 or later is required to support async/await.
    

You can check your Swift version by running:

swift --version

How to Run
----------

1.  **Save the Code:** Save the provided Swift code into a file named Mastermind.swift.
    
2.  **Make it Executable (Optional):** You can make the script executable for convenience.
    

chmod +x Mastermind.swift

1.  **Run the Game:** Execute the script directly from your terminal using the Swift interpreter.
    

swift Mastermind.swift

Or, if you made it executable:

./Mastermind.swift

How to Play
-----------

Once the game starts, it will automatically create a new session with the server.

*   You will be prompted to enter your guess.
    
*   A guess must be a **4-digit number** where each digit is between **1 and 6** (e.g., 1234).
    
*   After each guess, you will receive feedback:
    
*   B (Black): A correct digit in the correct position.
    
*   W (White): A correct digit in the wrong position.
    
*   The game ends when you guess the correct code (BBBB) or you type exit to quit.
    

### Example Gameplay

\=== Mastermind Challenge ===

Setting up a new session with the server…

Your new game is live! ID: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx

The secret code uses 4 digits, each from 1 to 6.

Type your guess (example: 3456) or type ‘exit’ to quit.

Guess #1 — enter your code: 1122

Hint: B

Guess #2 — enter your code: 3344

Hint: WW

Guess #3 — enter your code: exit

⚙️ Cleaning up before exit…

Server session cleanup complete.