// TotalTeca 2026 – traducción de la búsqueda del usuario a FTS5.
#include "totalteca/query.hpp"
#include "totalteca/idioma.hpp"

#include <cctype>
#include <vector>

namespace totalteca {

namespace {

struct Token {
    enum Kind { Word, Phrase, Or } kind;
    std::string text;
    bool negated = false;
    bool prefix = false;
};

std::string quote(const std::string& s) {
    std::string out = "\"";
    for (char c : s) {
        if (c == '"') out += "\"\"";
        else out += c;
    }
    return out + "\"";
}

bool is_or_word(const std::string& w) {
    return w == "O" || w == "o" || w == "OR" || w == "or" || w == "|";
}

std::vector<Token> tokenize(const std::string& q) {
    std::vector<Token> out;
    size_t i = 0;
    while (i < q.size()) {
        unsigned char c = q[i];
        if (std::isspace(c)) {
            ++i;
            continue;
        }
        bool neg = false;
        if (c == '-' && i + 1 < q.size() && !std::isspace(static_cast<unsigned char>(q[i + 1]))) {
            neg = true;
            ++i;
        }
        if (i < q.size() && q[i] == '"') {
            size_t end = q.find('"', i + 1);
            if (end == std::string::npos) end = q.size();
            std::string phrase = q.substr(i + 1, end - i - 1);
            i = end == q.size() ? end : end + 1;
            if (!phrase.empty()) out.push_back({Token::Phrase, phrase, neg, false});
            continue;
        }
        size_t start = i;
        while (i < q.size() && !std::isspace(static_cast<unsigned char>(q[i])) && q[i] != '"') ++i;
        std::string word = q.substr(start, i - start);
        if (word.empty()) continue;
        if (!neg && is_or_word(word)) {
            out.push_back({Token::Or, "", false, false});
            continue;
        }
        bool prefix = true;  // como CD Bank: "wemb" encuentra "Wembley"
        if (word.back() == '*') word.pop_back();
        while (!word.empty() && word.back() == '*') word.pop_back();
        if (word.empty()) continue;
        out.push_back({Token::Word, word, neg, prefix});
    }
    return out;
}

std::string term(const Token& t) {
    std::string s = quote(t.text);
    if (t.kind == Token::Word && t.prefix) s += "*";
    return s;
}

}  // namespace

std::string to_fts5(const std::string& user_query) {
    auto toks = tokenize(user_query);
    std::vector<std::string> groups;   // grupos unidos por AND; dentro, alternativas OR
    std::vector<std::string> negatives;
    std::vector<std::string> current;
    bool pending_or = false;

    auto flush = [&]() {
        if (current.empty()) return;
        if (current.size() == 1) groups.push_back(current[0]);
        else {
            std::string g = "(";
            for (size_t k = 0; k < current.size(); ++k) g += (k ? " OR " : "") + current[k];
            groups.push_back(g + ")");
        }
        current.clear();
    };

    for (const auto& t : toks) {
        if (t.kind == Token::Or) {
            pending_or = !current.empty();
            continue;
        }
        if (t.negated) {
            negatives.push_back(term(t));
            continue;
        }
        if (!pending_or) flush();
        current.push_back(term(t));
        pending_or = false;
    }
    flush();

    if (groups.empty()) {
        if (!negatives.empty())
            throw QueryError(tr("La búsqueda necesita al menos una palabra que incluir, no solo palabras excluidas."));
        throw QueryError(tr("Escribe algo que buscar."));
    }
    std::string out;
    for (size_t k = 0; k < groups.size(); ++k) out += (k ? " AND " : "") + groups[k];
    if (!negatives.empty()) {
        out = "(" + out + ")";
        for (const auto& n : negatives) out += " NOT " + n;
    }
    return out;
}

}  // namespace totalteca
