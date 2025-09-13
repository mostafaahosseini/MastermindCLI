
import Foundation

// MARK: - Models
struct CreateGameResponse: Decodable {
    let game_id: String
}

struct GuessRequest: Encodable {
    let game_id: String
    let guess: String
}

struct GuessResponse: Decodable {
    let black: Int
    let white: Int
}

struct ErrorResponse: Decodable, Error {
    let error: String
}

// MARK: - API Client
enum APIError: Error, CustomStringConvertible {
    case invalidURL
    case http(status: Int, message: String)
    case decoding(Error)
    case other(Error)
    var description: String {
        switch self {
        case .invalidURL: return "Invalid URL"
        case .http(let status, let message): return "HTTP \(status): \(message)"
        case .decoding(let e): return "Decoding error: \(e.localizedDescription)"
        case .other(let e): return e.localizedDescription
        }
    }
}

final class MastermindAPI {
    let baseURL = URL(string: "https://mastermind.darkube.app")!
    let session: URLSession
    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        self.session = URLSession(configuration: config)
    }

    func createGame() async throws -> String {
        let url = baseURL.appendingPathComponent("/game")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.addValue("application/json", forHTTPHeaderField: "Accept")
        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse else { throw APIError.invalidURL }
            if (200..<300).contains(http.statusCode) {
                let decoded = try JSONDecoder().decode(CreateGameResponse.self, from: data)
                return decoded.game_id
            } else {
                if let err = try? JSONDecoder().decode(ErrorResponse.self, from: data) {
                    throw APIError.http(status: http.statusCode, message: err.error)
                }
                throw APIError.http(status: http.statusCode, message: "Unexpected error")
            }
        } catch let e as APIError {
            throw e
        } catch {
            throw APIError.other(error)
        }
    }

    func makeGuess(gameID: String, guess: String) async throws -> GuessResponse {
        let url = baseURL.appendingPathComponent("/guess")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.addValue("application/json", forHTTPHeaderField: "Content-Type")
        req.addValue("application/json", forHTTPHeaderField: "Accept")
        let body = GuessRequest(game_id: gameID, guess: guess)
        req.httpBody = try JSONEncoder().encode(body)
        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse else { throw APIError.invalidURL }
            if (200..<300).contains(http.statusCode) {
                return try JSONDecoder().decode(GuessResponse.self, from: data)
            } else {
                if let err = try? JSONDecoder().decode(ErrorResponse.self, from: data) {
                    throw APIError.http(status: http.statusCode, message: err.error)
                }
                throw APIError.http(status: http.statusCode, message: "Unexpected error")
            }
        } catch let e as APIError {
            throw e
        } catch {
            throw APIError.other(error)
        }
    }

    func deleteGame(gameID: String) async throws {
        let url = baseURL.appendingPathComponent("/game/\(gameID)")
        var req = URLRequest(url: url)
        req.httpMethod = "DELETE"
        req.addValue("application/json", forHTTPHeaderField: "Accept")
        do {
            let (_, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse else { throw APIError.invalidURL }
            if http.statusCode == 204 {
                return
            } else if let data = try? await session.data(for: req).0,
                      let err = try? JSONDecoder().decode(ErrorResponse.self, from: data) {
                throw APIError.http(status: http.statusCode, message: err.error)
            } else {
                throw APIError.http(status: http.statusCode, message: "Unexpected error")
            }
        } catch let e as APIError {
            throw e
        } catch {
            throw APIError.other(error)
        }
    }
}

// MARK: - Utilities
func printHelp() {
    print("""
    Mastermind CLI
    دستورات:
      عدد چهاررقمی ۱..۶  → ارسال حدس (مثال: 1234)
      new               → شروع بازی جدید
      del               → حذف بازی فعلی از سرور
      exit              → خروج

    راهنمای امتیاز:
      B = مهره سیاه (عدد و جای درست)
      W = مهره سفید (عدد درست، جای اشتباه)
    """)
}

func isValidGuess(_ s: String) -> Bool {
    if s.count != 4 { return false }
    for ch in s {
        if ch < "1" || ch > "6" { return false }
    }
    return true
}

@main
struct App {
    static func main() async {
        let api = MastermindAPI()
        printHelp()
        var currentGameID: String? = nil

        func ensureGame() async -> String? {
            if let id = currentGameID { return id }
            do {
                let newID = try await api.createGame()
                currentGameID = newID
                print("🆕 بازی جدید ایجاد شد. game_id: \(newID)")
                return newID
            } catch {
                fputs("خطا در ساخت بازی: \(error)\n", stderr)
                return nil
            }
        }

        while true {
            if currentGameID == nil {
                _ = await ensureGame()
                if currentGameID == nil { break }
            }
            guard let gid = currentGameID else { break }
            print("\nحدس خود را وارد کنید (یا new / del / exit): ", terminator: "")
            guard let line = readLine()?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
                continue
            }
            if line == "exit" {
                // Try to delete game politely, ignore errors
                if let gid = currentGameID {
                    try? await api.deleteGame(gameID: gid)
                }
                print("خروج. موفق باشید!")
                return
            } else if line == "new" {
                // Delete previous and start new
                if let gid = currentGameID {
                    do { try await api.deleteGame(gameID: gid) } catch { }
                }
                currentGameID = nil
                continue
            } else if line == "del" {
                if let gid = currentGameID {
                    do {
                        try await api.deleteGame(gameID: gid)
                        print("بازی حذف شد.")
                    } catch {
                        fputs("خطا در حذف بازی: \(error)\n", stderr)
                    }
                    currentGameID = nil
                }
                continue
            } else if isValidGuess(line) {
                do {
                    let resp = try await api.makeGuess(gameID: gid, guess: line)
                    print("نتیجه → B:\(resp.black)  W:\(resp.white)")
                    if resp.black == 4 {
                        print("🎉 تبریک! کد را درست حدس زدید.")
                        // Start a new round automatically
                        do {
                            try await api.deleteGame(gameID: gid)
                        } catch {
                            // ignore
                        }
                        currentGameID = nil
                    }
                } catch {
                    fputs("خطا در ارسال حدس: \(error)\n", stderr)
                }
            } else {
                print("ورودی نامعتبر. حدس باید چهاررقمی بین ۱ تا ۶ باشد (مثال: 1234).")
            }
        }
    }
}
