require "garnet-lottie"
require "garnet-scene"

module Garnet::Lottie::Scene
  # Publishes *drawing* as the entity's `Graphics::Components::Picture`.
  def self.sync(entity : Entity, drawing : Graphics::Drawing) : Nil
    entity << Graphics::Components::Picture.new(drawing)
  end

  # Plays a Lottie `Player` on an entity. See `Plugin`.
  #
  # *markers* are optional named timeline markers; each one crossed during
  # playback is emitted as a `MarkerReached` world event.
  struct Composition < Garnet::Component
    getter player : Player
    getter markers : Animation::EventTrack(String)?

    def initialize(@player : Player, @markers : Animation::EventTrack(String)? = nil)
    end
  end

  # World event for one marker crossed by a `Composition`.
  record MarkerReached, entity : Garnet::Entity, marker : Animation::Marker(String) do
    # The marker's value.
    def name : String
      marker.value
    end
  end

  # Plays every `Composition` entity in a world.
  #
  # ```
  # world.add_plugin(Garnet::Lottie::Scene::Plugin.new)
  # badge = world.spawn(Garnet::Lottie::Scene::Composition.new(document.instantiate(:loop)), transform)
  # ```
  #
  # The `"lottie.animate"` system runs in `PostUpdate` (configurable). It
  # advances unpaused players by the frame delta and replaces the entity's
  # `Picture` only when the sampled drawing changes.
  class Plugin
    include Garnet::Plugin

    def initialize(*, @phase : Garnet::Schedule::Phase = :post_update, @order : Int32 = 0)
    end

    def build(world : Garnet::World) : Nil
      world.on_add(Composition) { |entity, composition| Scene.sync(entity, composition.player.drawing.get) }
      world.query(Composition) { |entity, composition| Scene.sync(entity, composition.player.drawing.get) }
      world.schedule.add(@phase, @order, name: "lottie.animate") { |w, seconds| animate(w, seconds) }
    end

    # Advances every unpaused composition by *seconds* and republishes changed drawings.
    def animate(world : Garnet::World, seconds : Float32) : Nil
      delta = seconds.to_f64.seconds
      world.query(Composition) do |entity, composition|
        player = composition.player
        if markers = composition.markers
          player.advance(delta, markers).each { |marker| world.emit(MarkerReached.new(entity, marker)) }
        else
          player.advance(delta)
        end
      end
      world.query(Composition, Garnet::Mut(Graphics::Components::Picture)) do |_, composition, picture|
        drawing = composition.player.drawing.get
        picture.value = Graphics::Components::Picture.new(drawing) unless picture.drawing.same?(drawing)
      end
    end
  end

  # Drives one player for one entity.
  #
  # DEPRECATED: Add a `Composition` component and install `Plugin` instead.
  class Binding
    def initialize(@entity : Entity, @player : Player)
      publish
    end

    # Publishes the player's current drawing.
    def publish : Nil
      Scene.sync(@entity, @player.drawing.get)
    end

    # Moves the playhead to *time* and publishes.
    def seek(time : Time::Span) : Nil
      @player.seek(time)
      publish
    end

    # Advances an unpaused player by *delta* and publishes.
    def advance(delta : Time::Span) : Nil
      return unless @player.timeline.playing? && !@entity.dead?
      @player.advance(delta)
      publish
    end

    # Advances by *delta*, publishes and returns the crossed markers.
    def advance(delta : Time::Span, events : Animation::EventTrack(T)) : Array(Animation::Marker(T)) forall T
      return [] of Animation::Marker(T) unless @player.timeline.playing? && !@entity.dead?
      crossed = @player.advance(delta, events)
      publish
      crossed
    end

    # Registers a system advancing this binding and dispatching crossed markers.
    def install(schedule : Schedule, events : Animation::EventTrack(T), phase : Schedule::Phase = :update,
                order : Int32 = 0, &on_marker : Animation::Marker(T) ->) forall T
      schedule.add(phase, order) { |_, seconds| advance(seconds.to_f64.seconds, events).each(&on_marker) }
    end

    # Registers a system advancing this binding.
    def install(schedule : Schedule, phase : Schedule::Phase = :update, order : Int32 = 0)
      schedule.add(phase, order) { |_, seconds| advance(seconds.to_f64.seconds) }
    end
  end
end
