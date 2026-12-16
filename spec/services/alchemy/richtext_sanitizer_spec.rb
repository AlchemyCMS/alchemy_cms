# frozen_string_literal: true

require "rails_helper"

RSpec.describe Alchemy::RichtextSanitizer do
  let(:ingredient) { Alchemy::Ingredients::Richtext.new(role: "text") }
  let(:ingredient_settings) { {} }
  let(:plugins) { [] }

  subject(:sanitizer) { described_class.new(ingredient) }

  before do
    allow(ingredient).to receive(:settings) { ingredient_settings.with_indifferent_access }
    allow(Alchemy::Tinymce).to receive(:plugins) { plugins }
  end

  describe "#settings" do
    subject(:settings) { sanitizer.settings }

    context "with explicit sanitizer settings" do
      let(:ingredient_settings) { {sanitizer: {tags: ["p"]}, tinymce: {toolbar: "bold"}} }

      it "uses them as is" do
        expect(settings[:tags]).to eq(["p"])
        expect(settings[:attributes]).to be_nil
      end
    end

    context "with the default toolbar" do
      let(:plugins) { Alchemy::Tinymce::DEFAULT_PLUGINS }

      it "allows the markup of the default buttons" do
        expect(settings[:tags]).to include(*%w[strong em s sub sup ol ul li a span p br hr])
        expect(settings[:tags]).not_to include("h1")
        expect(settings[:attributes]).to include(*%w[style href target rel id class title])
      end
    end

    context "with a String toolbar" do
      let(:ingredient_settings) { {tinymce: {toolbar: "bold | italic"}} }

      it { is_expected.to eq({tags: %w[br em p strong], attributes: []}) }
    end

    context "with an Array toolbar" do
      let(:ingredient_settings) { {tinymce: {toolbar: ["bold", "italic"]}} }

      it { is_expected.to eq({tags: %w[br em p strong], attributes: []}) }
    end

    context "with toolbar false" do
      let(:ingredient_settings) { {tinymce: {toolbar: false}} }

      it { is_expected.to eq({tags: %w[br p], attributes: []}) }
    end

    context "with numbered toolbars" do
      let(:ingredient_settings) { {tinymce: {toolbar1: "h2 bold", toolbar2: "italic"}} }

      it "uses them instead of the toolbar" do
        is_expected.to eq({tags: %w[br em h2 p strong], attributes: []})
      end
    end

    context "with unknown and legacy buttons" do
      let(:ingredient_settings) { {tinymce: {toolbar: "styleselect formatselect my_plugin"}} }

      it { is_expected.to eq({tags: %w[br p], attributes: []}) }
    end

    context "with the blocks button" do
      let(:ingredient_settings) { {tinymce: {toolbar: "blocks", block_formats: "Paragraph=p;Heading 2=h2"}} }

      it "allows the configured block formats" do
        is_expected.to eq({tags: %w[br h2 p], attributes: []})
      end

      context "with empty entries in block_formats" do
        let(:ingredient_settings) { {tinymce: {toolbar: "blocks", block_formats: "Paragraph=p;;Heading 2=h2;"}} }

        it "ignores them" do
          is_expected.to eq({tags: %w[br h2 p], attributes: []})
        end
      end

      context "without block_formats" do
        let(:ingredient_settings) { {tinymce: {toolbar: "blocks"}} }

        it "allows the TinyMCE default block formats" do
          is_expected.to eq({tags: %w[br h1 h2 h3 h4 h5 h6 p pre], attributes: []})
        end
      end
    end

    context "with the styles button" do
      let(:ingredient_settings) do
        {
          tinymce: {
            toolbar: "styles",
            style_formats: [
              {
                title: "Text styles",
                items: [
                  {title: "Red", inline: "span", classes: "red"},
                  {title: "Bold", format: "bold"},
                  {title: "Image", selector: "img", classes: "x"}
                ]
              }
            ]
          }
        }
      end

      it "allows the markup of the configured style formats" do
        is_expected.to eq({tags: %w[br p span strong], attributes: ["class"]})
      end

      context "without style_formats" do
        let(:ingredient_settings) { {tinymce: {toolbar: "styles"}} }

        it "allows the markup of the TinyMCE default style formats" do
          expect(settings[:tags]).to include(*%w[h1 h6 code pre blockquote div strong em s sub sup span])
          expect(settings[:attributes]).to eq(["style"])
        end
      end
    end

    it "derives the settings once per TinyMCE config" do
      expect(settings).to be(described_class.new(ingredient).settings)
    end

    context "with a link plugin loaded" do
      let(:plugins) { Alchemy::Tinymce::DEFAULT_PLUGINS }
      let(:ingredient_settings) { {tinymce: {toolbar: "bold"}} }

      it "allows links even without a link button" do
        is_expected.to eq({tags: %w[a br p strong], attributes: %w[class href rel target title]})
      end

      context "if the ingredient sets its own plugins" do
        let(:ingredient_settings) { {tinymce: {toolbar: "bold", plugins: "lists code"}} }

        it "uses them instead of the global plugins" do
          is_expected.to eq({tags: %w[br p strong], attributes: []})
        end
      end
    end

    context "with link plugins set on the ingredient" do
      context "as comma separated String" do
        let(:ingredient_settings) { {tinymce: {toolbar: "bold", plugins: "lists,link"}} }

        it { expect(settings[:tags]).to include("a") }
      end

      context "as Array" do
        let(:ingredient_settings) { {tinymce: {toolbar: "bold", plugins: ["alchemy_link"]}} }

        it { expect(settings[:tags]).to include("a") }
      end
    end

    context "with a toolbar without links" do
      let(:ingredient_settings) { {tinymce: {toolbar: "bold"}} }

      it "does not reuse settings derived for other global plugins" do
        expect(settings[:tags]).not_to include("a")
        allow(Alchemy::Tinymce).to receive(:plugins) { %w[link] }
        expect(described_class.new(ingredient).settings[:tags]).to include("a")
      end
    end

    context "with a toolbar from the global TinyMCE config" do
      before do
        allow(Alchemy::Tinymce).to receive(:init) { {toolbar: ["hr"]} }
      end

      it { is_expected.to eq({tags: %w[br hr p], attributes: []}) }
    end
  end

  describe "#sanitize" do
    subject { sanitizer.sanitize(html) }

    context "with links" do
      let(:ingredient_settings) { {tinymce: {toolbar: "bold alchemy_link"}} }
      let(:html) do
        %(<h1>A</h1><p><strong>B</strong> <a href="javascript:alert(1)" target="_blank">C</a><script>x</script></p>)
      end

      it "strips markup the toolbar cannot produce" do
        is_expected.not_to include("<h1", "<script", "javascript:")
        is_expected.to include("<strong>B</strong>", %(target="_blank"))
      end
    end

    context "with styles" do
      let(:ingredient_settings) { {tinymce: {toolbar: "underline"}} }
      let(:html) { %(<span style="text-decoration: underline; background: url(javascript:x)">u</span>) }

      it "scrubs dangerous css" do
        is_expected.to eq(%(<span style="text-decoration:underline;">u</span>))
      end
    end

    context "without HTML5 support" do
      let(:html) { "<p>A</p>" }

      before do
        allow(Rails::HTML::Sanitizer).to receive(:best_supported_vendor) { Rails::HTML4::Sanitizer }
      end

      it "uses the best supported sanitizer" do
        expect(Rails::HTML4::SafeListSanitizer).to receive(:new).and_call_original
        is_expected.to eq("<p>A</p>")
      end
    end

    context "with nil" do
      let(:html) { nil }

      it { is_expected.to eq("") }
    end
  end
end
