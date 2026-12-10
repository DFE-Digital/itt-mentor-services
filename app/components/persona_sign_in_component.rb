class PersonaSignInComponent < ApplicationComponent
  attr_reader :persona

  def initialize(persona, classes: [], html_attributes: {})
    super(classes:, html_attributes:)

    @persona = persona
  end

  # Reuse the linked uid so later sign ins resolve to the same record
  def persona_uid
    persona.dfe_sign_in_uid.presence || "persona-#{persona.email}"
  end

  def type_tag_colour
    case persona.first_name
    when "Anne"
      "purple"
    when "Patricia"
      "orange"
    when "Mary"
      "yellow"
    when "Colin"
      "blue"
    else
      "teal"
    end
  end
end
