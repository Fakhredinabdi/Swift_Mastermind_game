import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct NewGameResponse: Decodable {
    let game_id: String
}

struct GuessPayload: Encodable {
    let game_id: String
    let guess: String
}

struct Feedback: Decodable {
    let black: Int
    let white: Int
}

struct APIErrorResponse: Decodable {
    let error: String
}

enum NetworkError: Error, LocalizedError {
    case invalidServerURL
    case requestEncodingFailed(Error)
    case transportError(Error)
    case serverError(statusCode: Int, message: String)
    case decodingFailed(Error)
    case unexpectedResponse
    case noDataReceived

    var errorDescription: String? {
        switch self {
        case .invalidServerURL:
            return "Badly formed server address."
        case .requestEncodingFailed:
            return "Could not prepare request data."
        case .transportError(let error):
            return "Network issue: \(error.localizedDescription)"
        case .serverError(let statusCode, let message):
            let decodedMessage = (try? JSONDecoder().decode(APIErrorResponse.self, from: Data(message.utf8)))?.error ?? message
            return "Server responded with \(statusCode): \(decodedMessage)"
        case .decodingFailed:
            return "The server replied with unreadable data."
        case .unexpectedResponse:
            return "Response format from server was unexpected."
        case .noDataReceived:
            return "No data came back from the server."
        }
    }
}

actor MastermindAPIClient {
    private let apiRoot = "https://mastermind.darkube.app"
    private let urlSession: URLSession

    init(session: URLSession = .shared) {
        self.urlSession = session
    }

    func createNewGame() async throws -> String {
        guard let url = URL(string: "\(apiRoot)/game") else {
            throw NetworkError.invalidServerURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")

        let (data, response) = try await urlSession.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.unexpectedResponse
        }

        guard httpResponse.statusCode == 200 else {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NetworkError.serverError(statusCode: httpResponse.statusCode, message: errorMessage)
        }

        do {
            let gameResponse = try JSONDecoder().decode(NewGameResponse.self, from: data)
            return gameResponse.game_id
        } catch {
            throw NetworkError.decodingFailed(error)
        }
    }

    func submitGuess(guess: String, forGameID gameID: String) async throws -> Feedback {
        guard let url = URL(string: "\(apiRoot)/guess") else {
            throw NetworkError.invalidServerURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let payload = GuessPayload(game_id: gameID, guess: guess)
        do {
            request.httpBody = try JSONEncoder().encode(payload)
        } catch {
            throw NetworkError.requestEncodingFailed(error)
        }

        let (data, response) = try await urlSession.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.unexpectedResponse
        }

        guard httpResponse.statusCode == 200 else {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NetworkError.serverError(statusCode: httpResponse.statusCode, message: errorMessage)
        }
        
        do {
            let feedback = try JSONDecoder().decode(Feedback.self, from: data)
            return feedback
        } catch {
            throw NetworkError.decodingFailed(error)
        }
    }

    func deleteGame(withID gameID: String) async throws {
        guard !gameID.isEmpty else { return }
        guard let url = URL(string: "\(apiRoot)/game/\(gameID)") else {
            throw NetworkError.invalidServerURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        
        let (data, response) = try await urlSession.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.unexpectedResponse
        }

        if httpResponse.statusCode == 204 || httpResponse.statusCode == 404 {
            print("Server session cleanup complete.")
        } else {
            let errorMessage = String(data: data, encoding: .utf8) ?? "Could not remove game"
            throw NetworkError.serverError(statusCode: httpResponse.statusCode, message: errorMessage)
        }
    }
}

struct Mastermind {
    
    static func main() async {
        let apiClient = MastermindAPIClient()
        var currentGameID: String?
        var shouldExit = false

        defer {
            if let gameID = currentGameID {
                let semaphore = DispatchSemaphore(value: 0)
                Task {
                    await cleanupAndExit(using: apiClient, gameID: gameID)
                    semaphore.signal()
                }
                semaphore.wait()
            }
        }
        
        print("=== Mastermind Challenge ===")
        print("Setting up a new session with the server...")

        do {
            let gameID = try await apiClient.createNewGame()
            currentGameID = gameID
            print("Your new game is live! ID: \(gameID)")
            print("The secret code uses 4 digits, each from 1 to 6.")
            print("Type your guess (example: 3456) or type 'exit' to quit.")
        } catch {
            print("❌ Could not initialize the game.")
            print("Reason: \(error.localizedDescription)")
            shouldExit = true
        }
        
        if shouldExit { return }

        var attemptCounter = 1
        while let gameID = currentGameID {
            print("\nGuess #\(attemptCounter) — enter your code: ", terminator: "")
            
            guard let userInput = readLine() else {
                print("\nInput error. Ending game.")
                break
            }

            if userInput.lowercased() == "exit" {
                break
            }

            guard isValid(guess: userInput) else {
                print("⚠️ Enter a 4-digit number using digits 1 to 6 only.")
                continue
            }

            do {
                let feedback = try await apiClient.submitGuess(guess: userInput, forGameID: gameID)
                let feedbackString = formatFeedback(feedback)
                print("Hint: \(feedbackString)")

                if feedback.black == 4 {
                    print("\n🏆 Success! You cracked the code '\(userInput)' in \(attemptCounter) tries!")
                    currentGameID = nil
                } else {
                    attemptCounter += 1
                }

            } catch {
                print("\n⚠️ Guess submission failed: \(error.localizedDescription)")
                if let netError = error as? NetworkError, case .serverError(statusCode: 404, _) = netError {
                    print("Game session missing from server — possible timeout.")
                    currentGameID = nil
                }
            }
        }
    }

    static func formatFeedback(_ feedback: Feedback) -> String {
        if feedback.black == 0 && feedback.white == 0 {
            return "No matches"
        }
        
        let blackPegs = String(repeating: "B", count: feedback.black)
        let whitePegs = String(repeating: "W", count: feedback.white)
        
        return "\(blackPegs)\(whitePegs)"
    }

    static func isValid(guess: String) -> Bool {
        guard guess.count == 4 else { return false }
        return guess.allSatisfy { char in
            guard let digit = char.wholeNumberValue else { return false }
            return (1...6).contains(digit)
        }
    }

    static func cleanupAndExit(using client: MastermindAPIClient, gameID: String?) async {
        print("\n⚙️ Cleaning up before exit...")
        if let id = gameID {
            do {
                try await client.deleteGame(withID: id)
            } catch {
                print("Warning: Cleanup failed — \(error.localizedDescription)")
            }
        } else {
            print("No active session to close.")
        }
    }
}

let semaphore = DispatchSemaphore(value: 0)
Task {
    await Mastermind.main()
    semaphore.signal()
}
semaphore.wait()
