module ContentPipeline
  # Evaluates a boolean search expression against article text.
  #
  # Supports:
  #   - AND / OR / NOT operators (case-insensitive keywords)
  #   - Parentheses for grouping
  #   - Single- or double-quoted phrases:  'rental properties'
  #   - Bare words treated as terms
  #
  # Examples:
  #   ('rental properties' OR 'healthy homes') AND NZ
  #   landlord OR tenant NOT commercial
  #   "housing crisis"
  #
  # A nil/blank expression matches everything (no filter applied).
  class KeywordFilterService
    def initialize(expression)
      @expression = expression
    end

    def matches?(text)
      return true if @expression.blank?

      tokens = tokenize(@expression)
      node   = Parser.new(tokens).parse
      node.evaluate(text.to_s.downcase)
    end

    private

    # Returns an array of [:type, value?] pairs.
    def tokenize(expr)
      tokens = []
      i = 0
      while i < expr.length
        ch = expr[i]
        case ch
        when /\s/
          i += 1
        when "("
          tokens << [:lparen]
          i += 1
        when ")"
          tokens << [:rparen]
          i += 1
        when "'", '"'
          close = expr.index(ch, i + 1)
          close ||= expr.length - 1
          tokens << [:term, expr[(i + 1)...close]]
          i = close + 1
        else
          j = i
          j += 1 while j < expr.length && expr[j] !~ /[\s()'"]/
          word = expr[i...j]
          tokens << case word.upcase
                    when "AND" then [:and]
                    when "OR"  then [:or]
                    when "NOT" then [:not]
                    else            [:term, word]
                    end
          i = j
        end
      end
      tokens
    end

    # Recursive-descent parser.
    #
    # Grammar (highest to lowest precedence):
    #   expr      → or_expr
    #   or_expr   → and_expr  (OR and_expr)*
    #   and_expr  → not_expr  (AND not_expr)*
    #   not_expr  → NOT not_expr | primary
    #   primary   → TERM | LPAREN expr RPAREN
    class Parser
      def initialize(tokens)
        @tokens = tokens
        @pos    = 0
      end

      def parse
        parse_or
      end

      private

      def peek  = @tokens[@pos]
      def consume = @tokens[@pos].tap { @pos += 1 }

      def parse_or
        left = parse_and
        while peek&.first == :or
          consume
          left = OrNode.new(left, parse_and)
        end
        left
      end

      def parse_and
        left = parse_not
        while peek&.first == :and
          consume
          left = AndNode.new(left, parse_not)
        end
        left
      end

      def parse_not
        if peek&.first == :not
          consume
          NotNode.new(parse_not)
        else
          parse_primary
        end
      end

      def parse_primary
        token = peek
        return NullNode.new if token.nil?

        case token.first
        when :lparen
          consume
          node = parse_or
          consume if peek&.first == :rparen
          node
        when :term
          consume
          TermNode.new(token[1])
        else
          consume
          NullNode.new
        end
      end
    end

    # --- AST node types ---

    TermNode = Data.define(:term) do
      def evaluate(text) = text.include?(term.downcase)
    end

    AndNode = Data.define(:left, :right) do
      def evaluate(text) = left.evaluate(text) && right.evaluate(text)
    end

    OrNode = Data.define(:left, :right) do
      def evaluate(text) = left.evaluate(text) || right.evaluate(text)
    end

    NotNode = Data.define(:operand) do
      def evaluate(text) = !operand.evaluate(text)
    end

    # Used when parsing produces no usable node — matches everything.
    class NullNode
      def evaluate(_text) = true
    end
  end
end
